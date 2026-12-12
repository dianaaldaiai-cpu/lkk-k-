import SwiftUI

@main
struct PrayerAppApp: App {
    @StateObject private var store = AppStore()
    @Environment(\.scenePhase) private var phase

    init() { Notifier.shared.setup() }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .onAppear {
                    Notifier.shared.requestPermission { _ in store.reschedule() }
                }
                .onChange(of: phase) { p in
                    if p == .active {
                        store.done = Set(UserDefaults.standard.stringArray(forKey: "done") ?? [])
                        store.reschedule()
                    }
                }
        }
    }
}
