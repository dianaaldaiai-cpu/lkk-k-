import SwiftUI

enum Remote {
    /// Your Firebase project ID (Firebase console > Project settings). Leave as is to turn the feature off.
    static let projectId = "YOUR_PROJECT_ID"
    static var enabled: Bool { projectId != "YOUR_PROJECT_ID" && !projectId.isEmpty }
}

/// Reads config/app from Firestore over plain HTTPS (no SDK). Fails open: if the check can't
/// be done (offline, error), the app keeps working.
@MainActor
final class MaintenanceService: ObservableObject {
    @Published var on = false
    @Published var message = ""

    func refresh() async {
        guard Remote.enabled,
              let url = URL(string: "https://firestore.googleapis.com/v1/projects/\(Remote.projectId)/databases/(default)/documents/config/app")
        else { return }
        do {
            var req = URLRequest(url: url); req.timeoutInterval = 10; req.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code == 404 { on = false; return }
            guard code == 200,
                  let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let f = obj["fields"] as? [String: Any] else { return }
            on = ((f["maintenance"] as? [String: Any])?["booleanValue"] as? Bool) ?? false
            message = ((f["message"] as? [String: Any])?["stringValue"] as? String) ?? ""
        } catch { /* keep last known state */ }
    }
}

struct MaintenanceView: View {
    @ObservedObject private var ui = UIState.shared
    let message: String
    let retry: () -> Void
    var body: some View {
        Reveal {
            VStack(spacing: 16) {
                Image(systemName: "wrench.and.screwdriver").font(.system(size: 54)).foregroundColor(Theme.accent)
                Text("التطبيق في الصيانة").font(.system(size: 30, weight: .bold)).foregroundColor(Theme.ink)
                Text(message.isEmpty ? "نرجع قريب إن شاء الله." : message)
                    .multilineTextAlignment(.center).foregroundColor(Theme.ink2)
                Button(action: retry) { PrimaryLabel("حاول مرة ثانية") }.buttonStyle(PressStyle()).padding(.top, 8)
            }
            .padding(28)
        }
    }
}
