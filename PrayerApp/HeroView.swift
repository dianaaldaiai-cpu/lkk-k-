import SwiftUI

/// Sun/moon arc with the next prayer and a rolling countdown. Drawn in a 357x208 box and scaled to fit.
struct HeroView: View {
    @ObservedObject private var ui = UIState.shared
    @EnvironmentObject var store: AppStore
    let st: PrayerState
    let now: Date

    static let cx = 178.5
    static let cy = 168.0
    static let r = 150.0
    static let ticks: [(Prayer, Double)] = [
        (.fajr, 0.03), (.sunrise, 0.12), (.dhuhr, 0.5), (.asr, 0.7), (.maghrib, 0.88), (.isha, 0.97),
    ]

    static func pt(_ t: Double, _ rad: Double) -> CGPoint {
        let th = Double.pi + 0.16 - t * (Double.pi + 0.32)
        return CGPoint(x: cx + rad * cos(th), y: cy - rad * sin(th))
    }

    /// Position of the sun (or moon at night) along the arc, 0...1.
    private var bodyPos: (t: Double, moon: Bool) {
        let a = st.prev, b = st.after
        let span = max(1, b.at.timeIntervalSince(a.at))
        let f = min(1, max(0, now.timeIntervalSince(a.at) / span))
        if a.prayer == .isha { return (0.2 + 0.6 * f, true) }
        let ta = HeroView.ticks.first(where: { $0.0 == a.prayer })?.1 ?? 0.5
        let tb = HeroView.ticks.first(where: { $0.0 == b.prayer })?.1 ?? 0.5
        return (ta + (tb - ta) * f, false)
    }

    var body: some View {
        let b = bodyPos
        let p = HeroView.pt(b.t, HeroView.r)
        let seconds = max(0, Int(st.next.at.timeIntervalSince(now)))
        let clock = String(format: "%02d:%02d:%02d", seconds / 3600, (seconds / 60) % 60, seconds % 60)
        let fade = min(1, max(0, 1 - (p.y - HeroView.cy) / 22))

        return GeometryReader { g in
            ZStack(alignment: .topLeading) {
                Rectangle().fill(Theme.ink2.opacity(0.35)).frame(width: 357, height: 1)
                    .position(x: 178.5, y: HeroView.cy)
                ArcShape(to: 1)
                    .stroke(Theme.ink2.opacity(0.4), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [2, 7]))
                ArcShape(to: b.t)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))

                ForEach(HeroView.ticks, id: \.0) { tk in
                    Circle().fill(tk.0 == st.next.prayer ? Theme.accent : Theme.ink2)
                        .frame(width: 5, height: 5)
                        .position(HeroView.pt(tk.1, HeroView.r))
                    Text(tk.0.name)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(tk.0 == st.next.prayer ? Theme.accent : Theme.ink2)
                        .fixedSize()
                        .position(HeroView.pt(tk.1, 128))
                }

                celestial(moon: b.moon)
                    .position(p)
                    .opacity(fade)
                    .animation(.linear(duration: 1), value: b.t)

                VStack(spacing: 0) {
                    Text("الصلاة الجاية").font(.system(size: 11)).foregroundColor(Theme.ink2)
                    Text(st.next.prayer.name).font(.system(size: 28, weight: .bold)).foregroundColor(Theme.accent)
                    RollingClock(text: clock)
                    Text(timeText(st.next.at, tz: store.tz)).font(.system(size: 12)).foregroundColor(Theme.ink2)
                }
                .frame(width: 200)
                .position(x: 178.5, y: 124)
            }
            .frame(width: 357, height: 208, alignment: .topLeading)
            .scaleEffect(g.size.width / 357, anchor: .topLeading)
        }
        .aspectRatio(357.0 / 208.0, contentMode: .fit)
        .environment(\.layoutDirection, .leftToRight)
    }

    @ViewBuilder private func celestial(moon: Bool) -> some View {
        if moon {
            ZStack {
                Circle().fill(RadialGradient(colors: [Color(hex: "dfe8ff").opacity(0.6), Color(hex: "dfe8ff").opacity(0)],
                                             center: .center, startRadius: 0, endRadius: 30))
                    .frame(width: 60, height: 60)
                Circle().fill(Color(hex: "eef3ff")).frame(width: 26, height: 26)
                    .mask(
                        ZStack {
                            Rectangle().fill(Color.black)
                            Circle().fill(Color.black).frame(width: 26, height: 26)
                                .offset(x: 8, y: -6).blendMode(.destinationOut)
                        }
                        .compositingGroup()
                    )
            }
        } else {
            ZStack {
                Circle().fill(RadialGradient(colors: [Color(hex: "fff2b8").opacity(0.95), Color(hex: "ffd27a").opacity(0.45), Color(hex: "ffd27a").opacity(0)],
                                             center: .center, startRadius: 0, endRadius: 34))
                    .frame(width: 68, height: 68)
                Circle().fill(Color(hex: "fff4c4")).frame(width: 22, height: 22)
            }
        }
    }
}

private struct ArcShape: Shape {
    var to: Double
    var animatableData: Double {
        get { to }
        set { to = newValue }
    }
    func path(in rect: CGRect) -> Path {
        var p = Path()
        guard to > 0.001 else { return p }
        let n = max(2, Int(80 * to))
        p.move(to: HeroView.pt(0, HeroView.r))
        for i in 1...n { p.addLine(to: HeroView.pt(to * Double(i) / Double(n), HeroView.r)) }
        return p
    }
}

/// HH:MM:SS where every character rolls vertically when it changes.
struct RollingClock: View {
    @ObservedObject private var ui = UIState.shared
    let text: String
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(text.enumerated()), id: \.offset) { item in
                RollChar(ch: String(item.element))
            }
        }
    }
}

private struct RollChar: View {
    @ObservedObject private var ui = UIState.shared
    let ch: String
    var body: some View {
        ZStack {
            Text(ch)
                .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(Theme.ink)
                .id(ch)
                .transition(.asymmetric(
                    insertion: .move(edge: .bottom).combined(with: .opacity),
                    removal: .move(edge: .top).combined(with: .opacity)))
        }
        .frame(width: ch == ":" ? 12 : 23, height: 44)
        .clipped()
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: ch)
    }
}
