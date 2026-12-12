import Foundation

enum Prayer: String, CaseIterable, Identifiable {
    case fajr, sunrise, dhuhr, asr, maghrib, isha
    var id: String { rawValue }
    var name: String {
        switch self {
        case .fajr: return "الفجر"
        case .sunrise: return "الشروق"
        case .dhuhr: return "الظهر"
        case .asr: return "العصر"
        case .maghrib: return "المغرب"
        case .isha: return "العشاء"
        }
    }
    var isPrayer: Bool { self != .sunrise }
}

enum Method: String, CaseIterable, Identifiable {
    case ummAlQura, mwl, kuwait, egypt, isna
    var id: String { rawValue }
    var title: String {
        switch self {
        case .ummAlQura: return "أم القرى"
        case .mwl: return "رابطة العالم الإسلامي"
        case .kuwait: return "الكويت"
        case .egypt: return "الهيئة المصرية"
        case .isna: return "أمريكا الشمالية (ISNA)"
        }
    }
    var fajrAngle: Double {
        switch self {
        case .ummAlQura: return 18.5
        case .mwl, .kuwait: return 18
        case .egypt: return 19.5
        case .isna: return 15
        }
    }
    /// nil means Isha = Maghrib + 90 minutes (120 in Ramadan)
    var ishaAngle: Double? {
        switch self {
        case .ummAlQura: return nil
        case .mwl: return 17
        case .kuwait: return 17.5
        case .egypt: return 17.5
        case .isna: return 15
        }
    }
}

struct Place: Codable, Equatable {
    var lat: Double
    var lng: Double
    var name: String
}

private let rad = Double.pi / 180

private func sunPosition(_ ms: Double) -> (dec: Double, eq: Double) {
    let d = ms / 864e5 + 2440587.5 - 2451545
    let g = (357.529 + 0.98560028 * d) * rad
    let q = 280.459 + 0.98564736 * d
    let L = (q + 1.915 * sin(g) + 0.02 * sin(2 * g)) * rad
    let e = (23.439 - 36e-8 * d) * rad
    let ra = atan2(cos(e) * sin(L), cos(L)) / rad
    var diff = (q - ra).truncatingRemainder(dividingBy: 360)
    diff = (diff + 540).truncatingRemainder(dividingBy: 360) - 180
    return (asin(sin(e) * sin(L)), diff / 15)
}

/// Astronomical prayer times for the calendar day of `date` in `tz`.
func prayerTimes(on date: Date, place: Place, method: Method,
                 offsets: [String: Int], tz: TimeZone) -> [Prayer: Date] {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = tz
    let c = cal.dateComponents([.year, .month, .day], from: date)
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC")!
    let base = utc.date(from: DateComponents(year: c.year, month: c.month, day: c.day, hour: 12))!
        .timeIntervalSince1970 * 1000
    let noonUT = base - place.lng / 15 * 36e5
    let s = sunPosition(noonUT)
    let noon = noonUT - s.eq * 36e5
    let f = place.lat * rad

    func ha(_ alt: Double) -> Double {
        let v = (sin(alt * rad) - sin(f) * sin(s.dec)) / (cos(f) * cos(s.dec))
        return acos(max(-1, min(1, v))) / rad / 15 * 36e5
    }
    let asrAlt = atan(1 / (1 + tan(abs(f - s.dec)))) / rad
    let maghrib = noon + ha(-0.833)
    let ramadan = Calendar(identifier: .islamicUmmAlQura).component(.month, from: date) == 9
    func o(_ p: Prayer) -> Double { Double(offsets[p.rawValue] ?? 0) * 6e4 }

    let ishaMs: Double
    if let ia = method.ishaAngle { ishaMs = noon + ha(-ia) }
    else { ishaMs = maghrib + (ramadan ? 120 : 90) * 6e4 }

    let ms: [Prayer: Double] = [
        .fajr: noon - ha(-method.fajrAngle) + o(.fajr),
        .sunrise: noon - ha(-0.833),
        .dhuhr: noon + 6e4 + o(.dhuhr),
        .asr: noon + ha(asrAlt) + o(.asr),
        .maghrib: maghrib + o(.maghrib),
        .isha: ishaMs + o(.isha),
    ]
    return ms.mapValues { Date(timeIntervalSince1970: $0 / 1000) }
}
