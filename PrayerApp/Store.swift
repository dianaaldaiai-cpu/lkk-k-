import Foundation
import CoreLocation
import SwiftUI

struct PrayerEvent: Identifiable, Equatable {
    let prayer: Prayer
    let at: Date
    let id: String
}

struct PrayerState {
    let prev: PrayerEvent
    let current: PrayerEvent?   // last event if it is a real prayer (not sunrise)
    let next: PrayerEvent
    let after: PrayerEvent      // the very next event, sunrise included
    let today: [PrayerEvent]
}

final class AppStore: ObservableObject {
    private let ud = UserDefaults.standard
    let tz = TimeZone.current

    @Published var place: Place { didSet { persist(); reschedule() } }
    @Published var method: Method { didSet { persist(); reschedule() } }
    @Published var offsets: [String: Int] { didSet { persist(); reschedule() } }
    @Published var done: Set<String> { didSet { ud.set(Array(done), forKey: "done") } }
    @Published var snoozedUntil: Date = .distantPast

    init() {
        if let d = ud.data(forKey: "place"), let p = try? JSONDecoder().decode(Place.self, from: d) { place = p }
        else { place = Place(lat: 21.3891, lng: 39.8579, name: "مكة المكرمة") }
        method = Method(rawValue: ud.string(forKey: "method") ?? "") ?? .ummAlQura
        offsets = (ud.dictionary(forKey: "offsets") as? [String: Int]) ?? [:]
        done = Set(ud.stringArray(forKey: "done") ?? [])
    }

    private func persist() {
        if let d = try? JSONEncoder().encode(place) { ud.set(d, forKey: "place") }
        ud.set(method.rawValue, forKey: "method")
        ud.set(offsets, forKey: "offsets")
    }

    private func dayKey(_ date: Date) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = tz
        return f.string(from: date)
    }

    func events(dayOffset: Int, from now: Date = Date()) -> [PrayerEvent] {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let day = cal.date(byAdding: .day, value: dayOffset, to: now)!
        let t = prayerTimes(on: day, place: place, method: method, offsets: offsets, tz: tz)
        let key = dayKey(day)
        return Prayer.allCases.map { PrayerEvent(prayer: $0, at: t[$0]!, id: key + "-" + $0.rawValue) }
    }

    func state(at now: Date) -> PrayerState {
        let all = events(dayOffset: -1, from: now) + events(dayOffset: 0, from: now) + events(dayOffset: 1, from: now)
        let i = max(1, all.firstIndex(where: { $0.at > now }) ?? 1)
        let last = all[i - 1]
        let next = all[i...].first(where: { $0.prayer.isPrayer })!
        return PrayerState(prev: last, current: last.prayer.isPrayer ? last : nil, next: next, after: all[i],
                           today: events(dayOffset: 0, from: now))
    }

    func markDone(_ id: String) {
        done.insert(id)
        Notifier.shared.cancelFollowUps(for: id)
    }

    func reschedule() { Notifier.shared.schedule(store: self) }
}

final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var message = ""
    var onPlace: ((Place) -> Void)?

    override init() { super.init(); manager.delegate = self }

    func request() {
        message = "جاري تحديد موقعك..."
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        else { manager.requestLocation() }
    }

    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        switch m.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways: m.requestLocation()
        case .denied, .restricted: message = "الموقع مقفل. فعّله من إعدادات الآيفون أو اكتب الإحداثيات بنفسك."
        default: break
        }
    }

    func locationManager(_ m: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        guard let l = locs.last else { return }
        CLGeocoder().reverseGeocodeLocation(l) { [weak self] marks, _ in
            let name = marks?.first?.locality ?? "موقعي"
            DispatchQueue.main.async {
                self?.onPlace?(Place(lat: l.coordinate.latitude, lng: l.coordinate.longitude, name: name))
                self?.message = "تم تحديد موقعك: " + name
            }
        }
    }

    func locationManager(_ m: CLLocationManager, didFailWithError error: Error) {
        message = "ما قدرت أحدد موقعك. اكتب الإحداثيات بنفسك."
    }
}
