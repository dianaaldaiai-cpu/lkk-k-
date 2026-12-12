import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: AppStore
    @State private var reminder: PrayerEvent?
    @State private var tab = 0
    @StateObject private var maint = MaintenanceService()
    @ObservedObject private var ui = UIState.shared
    @State private var pingMessage: String?
    private let slow = Timer.publish(every: 60, on: .main, in: .common).autoconnect()
    private let fast = Timer.publish(every: 8, on: .main, in: .common).autoconnect()
    private let poll = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            SkyBackground()
            Group {
                switch tab {
                case 0: TodayView()
                case 1: AzkarView()
                case 2: SoonView()
                default: SettingsView()
                }
            }
            .id(tab)
            .transition(.opacity.combined(with: .scale(scale: 0.98)))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 84) }
            FloatingTabBar(selection: $tab)
            if let r = reminder {
                ReminderView(event: r) { reminder = nil }
                    .zIndex(1)
            }
        }
        .overlay {
            if let m = pingMessage { PingView(message: m) { pingMessage = nil } }
            if ui.maintenance { MaintenanceView(message: ui.maintMsg) { Task { await ui.poll() } } }
            else if maint.on { MaintenanceView(message: maint.message) { Task { await maint.refresh() } } }
        }
        .onReceive(slow) { _ in Task { await maint.refresh() } }
        .onReceive(fast) { _ in Task { await ui.poll() } }
        .task { await ui.poll() }
        .onChange(of: ui.pingId) { _ in if ui.online, let m = ui.takePing() { pingMessage = m } }
        .onChange(of: ui.showAzkar) { v in if !v && tab == 1 { tab = 0 } }
        .task { await maint.refresh() }
        .onReceive(poll) { now in check(now) }
        .onAppear { check(Date()) }
        .animation(.easeInOut(duration: 0.3), value: tab)
        .animation(.easeInOut(duration: 1.4), value: ui.phase)
        .preferredColorScheme(ui.phase.isLight ? .light : .dark)
    }

    /// Updates the sky and shows the full-screen nag whenever the current prayer isn't marked as prayed.
    private func check(_ now: Date) {
        let st = store.state(at: now)
        let p = Phase.of(st.prev.prayer)
        if ui.phase != p { ui.phase = p }
        guard reminder == nil, now > store.snoozedUntil,
              let cur = st.current,
              now.timeIntervalSince(cur.at) < 60 * 60,
              !store.done.contains(cur.id) else { return }
        reminder = cur
    }
}

struct ReminderView: View {
    @ObservedObject private var ui = UIState.shared
    @EnvironmentObject var store: AppStore
    let event: PrayerEvent
    let close: () -> Void
    @State private var prayed = false

    var body: some View {
        Reveal {
            ScrollView {
                VStack(spacing: 18) {
                    if !prayed {
                        Spacer(minLength: 70)
                        ZStack {
                            PulseRings()
                            AppMark(size: 96)
                        }.frame(height: 200)
                        Text("روح صلّ يا حلو").font(.system(size: 40, weight: .bold)).foregroundColor(Theme.accent)
                        Text("حان وقت صلاة \(event.prayer.name)").font(.title2.bold()).foregroundColor(Theme.ink)
                        Text("قم توضأ، والباقي يقدر ينتظر.").foregroundColor(Theme.ink2)
                        Button { withAnimation { prayed = true }; store.markDone(event.id) } label: {
                            PrimaryLabel("صليت الحمد لله")
                        }.buttonStyle(PressStyle())
                        Button {
                            store.snoozedUntil = Date().addingTimeInterval(300); close()
                        } label: { SecondaryLabel("ذكرني بعد 5 دقائق") }
                    } else {
                        Spacer(minLength: 50)
                        Text("تقبل الله منك. قل بعد الصلاة:").font(.title3.bold()).foregroundColor(Theme.ink)
                        ForEach(Array(duaLines.enumerated()), id: \.offset) { item in
                            Text(item.element).font(.custom("Geeza Pro", size: 22))
                                .multilineTextAlignment(.center).lineSpacing(10).foregroundColor(Theme.ink)
                        }
                        Button { close() } label: { PrimaryLabel("خلصت") }.buttonStyle(PressStyle())
                    }
                }
                .padding(24)
            }
        }
    }
}

let duaLines = [
    "أَسْتَغْفِرُ اللَّهَ (ثلاث مرات)",
    "اللَّهُمَّ أَنْتَ السَّلَامُ وَمِنْكَ السَّلَامُ، تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ",
    "اللَّهُمَّ أَعِنِّي عَلَى ذِكْرِكَ وَشُكْرِكَ وَحُسْنِ عِبَادَتِكَ",
    "سُبْحَانَ اللَّهِ (33)، الْحَمْدُ لِلَّهِ (33)، اللَّهُ أَكْبَرُ (33)",
    "لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ، وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ",
]

/// Floating glass bar with a pill that slides to the selected tab.
struct FloatingTabBar: View {
    @ObservedObject private var ui = UIState.shared
    @Binding var selection: Int
    @Namespace private var ns

    private var items: [(Int, String, String)] {
        let all: [(Int, String, String)] = [
            (0, "اليوم", "moon.stars"),
            (1, "الأذكار", "book"),
            (2, ui.videos ? "الفيديو" : (ui.tasbih ? "المسبحة" : "قريبًا"), ui.videos ? "play.rectangle" : (ui.tasbih ? "circle.dotted" : "hourglass")),
            (3, "الإعدادات", "gearshape"),
        ]
        return all.filter { ui.showAzkar || $0.0 != 1 }
    }

    var body: some View {
        VStack {
            Spacer()
            HStack(spacing: 2) {
                ForEach(items, id: \.0) { it in
                    Button {
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) { selection = it.0 }
                    } label: {
                        VStack(spacing: 2) {
                            Image(systemName: it.2).font(.system(size: 18, weight: .semibold))
                            Text(it.1).font(.system(size: 11, weight: .semibold))
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 9)
                        .foregroundColor(selection == it.0 ? Theme.onAccent : Theme.ink2)
                        .background(
                            ZStack {
                                if selection == it.0 {
                                    Capsule().fill(Theme.accent).matchedGeometryEffect(id: "pill", in: ns)
                                }
                            }
                        )
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(6)
            .background(ZStack {
                Rectangle().fill(.ultraThinMaterial)
                Rectangle().fill(Theme.tint.opacity(ui.barAlpha))
            })
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Theme.line))
            .shadow(color: .black.opacity(0.28), radius: 18, y: 8)
            .padding(.horizontal, 22)
            .padding(.bottom, 6)
        }
    }
}

struct PingView: View {
    @ObservedObject private var ui = UIState.shared
    let message: String
    let close: () -> Void
    var body: some View {
        Reveal {
            VStack(spacing: 16) {
                ZStack { PulseRings(); AppMark(size: 84) }.frame(height: 180)
                Text(ui.title).font(.system(size: 30, weight: .bold)).foregroundColor(Theme.accent)
                Text(message).font(.title2).multilineTextAlignment(.center).foregroundColor(Theme.ink)
                Button(action: close) { PrimaryLabel("تمام") }.buttonStyle(PressStyle())
            }
            .padding(28)
        }
    }
}
