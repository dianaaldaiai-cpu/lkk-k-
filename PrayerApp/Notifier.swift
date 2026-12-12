import Foundation
import UserNotifications

/// Schedules local notifications: at each adhan, then follow-ups 10 and 20 minutes later
/// until the user taps "صليت". iOS allows 64 pending notifications, so we schedule 4 days.
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()
    private let center = UNUserNotificationCenter.current()
    private let days = 4

    func setup() {
        center.delegate = self
        let done = UNNotificationAction(identifier: "DONE", title: "صليت", options: [])
        let snooze = UNNotificationAction(identifier: "SNOOZE", title: "ذكرني بعد 5 دقائق", options: [])
        center.setNotificationCategories([
            UNNotificationCategory(identifier: "PRAYER", actions: [done, snooze], intentIdentifiers: [], options: [])
        ])
    }

    func requestPermission(_ completion: ((Bool) -> Void)? = nil) {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
            DispatchQueue.main.async { completion?(ok) }
        }
    }

    func schedule(store: AppStore) {
        center.removeAllPendingNotificationRequests()
        let now = Date()
        for d in 0..<days {
            for e in store.events(dayOffset: d, from: now) where e.prayer.isPrayer {
                if store.done.contains(e.id) { continue }
                let steps: [(Int, String)] = [
                    (0, "حان وقت صلاة \(e.prayer.name). روح صلّ يا حلو."),
                    (10, "لسا ما صليت \(e.prayer.name)؟ قم صلّ يا حلو."),
                    (20, "صلاة \(e.prayer.name) تنتظرك. لا تأخرها أكثر."),
                ]
                for (i, step) in steps.enumerated() {
                    let when = e.at.addingTimeInterval(Double(step.0) * 60)
                    guard when > now else { continue }
                    add(id: "\(e.id)#\(i)", pid: e.id, title: "روح صلّ يا حلو", body: step.1, at: when)
                }
            }
        }
    }

    private func add(id: String, pid: String, title: String, body: String, at: Date) {
        let c = UNMutableNotificationContent()
        c.title = title; c.body = body; c.sound = .default
        c.categoryIdentifier = "PRAYER"; c.userInfo = ["pid": pid]
        let t = UNTimeIntervalNotificationTrigger(timeInterval: max(1, at.timeIntervalSinceNow), repeats: false)
        center.add(UNNotificationRequest(identifier: id, content: c, trigger: t))
    }

    func sendTest() {
        add(id: "test", pid: "test", title: "روح صلّ يا حلو", body: "هذا تنبيه تجريبي.", at: Date().addingTimeInterval(5))
    }

    func cancelFollowUps(for pid: String) {
        center.removePendingNotificationRequests(withIdentifiers: (0..<3).map { "\(pid)#\($0)" })
    }

    // Show banner and sound even when the app is open.
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification,
                                withCompletionHandler h: @escaping (UNNotificationPresentationOptions) -> Void) {
        h([.banner, .sound])
    }

    func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse,
                                withCompletionHandler h: @escaping () -> Void) {
        let pid = r.notification.request.content.userInfo["pid"] as? String ?? ""
        switch r.actionIdentifier {
        case "DONE":
            var d = Set(UserDefaults.standard.stringArray(forKey: "done") ?? [])
            d.insert(pid)
            UserDefaults.standard.set(Array(d), forKey: "done")
            cancelFollowUps(for: pid)
        case "SNOOZE":
            add(id: "\(pid)#snooze", pid: pid, title: "روح صلّ يا حلو", body: "صار لها 5 دقائق. قم صلّ.", at: Date().addingTimeInterval(300))
        default: break
        }
        h()
    }
}
