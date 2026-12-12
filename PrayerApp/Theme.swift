import SwiftUI

// MARK: - Phases and palettes

/// The five "skies" of the day. The current prayer period decides which one is shown.
enum Phase: String, CaseIterable {
    case dawn, noon, asr, sunset, night

    var isLight: Bool { self == .noon || self == .asr }

    static func of(_ p: Prayer) -> Phase {
        switch p {
        case .fajr: return .dawn
        case .sunrise, .dhuhr: return .noon
        case .asr: return .asr
        case .maghrib: return .sunset
        case .isha: return .night
        }
    }
}

struct Palette {
    let sky1: Color
    let sky2: Color
    let sky3: Color
    let ink: Color
    let ink2: Color
    let accent: Color
    let tint: Color
    let onAccent: Color
    let stars: Double

    init(_ s1: String, _ s2: String, _ s3: String, ink: String, ink2: String, accent: String,
         tint: String, onAccent: String, stars: Double) {
        sky1 = Color(hex: s1); sky2 = Color(hex: s2); sky3 = Color(hex: s3)
        self.ink = Color(hex: ink); self.ink2 = Color(hex: ink2); self.accent = Color(hex: accent)
        self.tint = Color(hex: tint); self.onAccent = Color(hex: onAccent); self.stars = stars
    }
}

let palettes: [Phase: Palette] = [
    .dawn: Palette("26306b", "6c4a8a", "ffb27a", ink: "fff6ee", ink2: "e8d3e4", accent: "ffd08a",
                   tint: "1a1440", onAccent: "1c1404", stars: 0.5),
    .noon: Palette("2f7fe0", "8ccaf7", "ffffff", ink: "0a2342", ink2: "38567c", accent: "a84e00",
                   tint: "ffffff", onAccent: "ffffff", stars: 0),
    .asr: Palette("4a8fd8", "f3c27a", "fff1c9", ink: "2a1a05", ink2: "6b4a1f", accent: "9a420a",
                  tint: "fff7e6", onAccent: "ffffff", stars: 0),
    .sunset: Palette("3b2a73", "d9587a", "ffb35c", ink: "fff3ea", ink2: "f5d2de", accent: "ffd27a",
                     tint: "2a123f", onAccent: "1c1404", stars: 0.25),
    .night: Palette("070c1f", "0f1d45", "1c3a6e", ink: "eef2ff", ink2: "9fb0d6", accent: "f2c66a",
                    tint: "0a1230", onAccent: "1c1404", stars: 1),
]

/// Colours for the current phase. Views that use these observe `UIState.shared` so they refresh when it changes.
enum Theme {
    static var phase: Phase { UIState.shared.phase }
    static var pal: Palette { palettes[phase] ?? palettes[.night]! }
    static var ink: Color { pal.ink }
    static var ink2: Color { pal.ink2 }
    static var mute: Color { pal.ink2 }
    static var tint: Color { pal.tint }
    static var accent: Color { UIState.shared.accentUser ?? pal.accent }
    static var gold: Color { accent }
    static var onAccent: Color { UIState.shared.accentUser != nil ? Color(hex: "1c1404") : pal.onAccent }
    static var card: Color { pal.tint.opacity(UIState.shared.cardAlpha) }
    static var line: Color { pal.ink.opacity(0.16) }
    static var ok: Color { phase.isLight ? Color(hex: "0f7a6b") : Color(hex: "7fd8cc") }
}

// MARK: - Sky

struct SkyBackground: View {
    @ObservedObject private var ui = UIState.shared

    var body: some View {
        ZStack {
            ForEach(Phase.allCases, id: \.self) { p in
                SkyLayer(pal: palettes[p] ?? palettes[.night]!)
                    .opacity(ui.phase == p ? 1 : 0)
            }
            Stars()
                .opacity((palettes[ui.phase] ?? palettes[.night]!).stars)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

private struct SkyLayer: View {
    let pal: Palette
    var body: some View {
        ZStack {
            LinearGradient(colors: [pal.sky1, pal.sky2], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [pal.sky3.opacity(0.9), pal.sky3.opacity(0)], center: .bottom,
                           startRadius: 0, endRadius: 520)
        }
    }
}

private struct Stars: View {
    private static let pts: [(Double, Double, Double, Double)] = (0..<46).map { i -> (Double, Double, Double, Double) in
        let a = Double((i * 7919) % 1000) / 1000
        let b = Double((i * 104729 + 13) % 997) / 997
        return (a, b * 0.6, 0.7 + Double(i % 3) * 0.45, Double(i) * 0.7)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0)) { ctx in
            Canvas { gc, size in
                let t = ctx.date.timeIntervalSinceReferenceDate
                for s in Stars.pts {
                    let o = 0.3 + 0.7 * (0.5 + 0.5 * sin(t * 1.3 + s.3))
                    let r = s.2
                    let rect = CGRect(x: s.0 * size.width, y: s.1 * size.height, width: r * 2, height: r * 2)
                    gc.fill(Path(ellipseIn: rect), with: .color(Color.white.opacity(o)))
                }
            }
        }
    }
}

// MARK: - Shared building blocks

struct Card<Content: View>: View {
    @ObservedObject private var ui = UIState.shared
    let pad: CGFloat
    let content: Content
    init(pad: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.pad = pad
        self.content = content()
    }
    var body: some View {
        content
            .padding(pad)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ZStack {
                Rectangle().fill(.ultraThinMaterial)
                Rectangle().fill(Theme.card)
            })
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Theme.line))
    }
}

struct PageHeader: View {
    @ObservedObject private var ui = UIState.shared
    let title: String
    init(_ title: String) { self.title = title }
    var body: some View {
        Text(title)
            .font(.system(size: 28, weight: .bold))
            .foregroundColor(Theme.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 6)
    }
}

struct PrimaryLabel: View {
    @ObservedObject private var ui = UIState.shared
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.headline)
            .frame(maxWidth: .infinity).padding(.vertical, 15)
            .foregroundColor(Theme.onAccent)
            .background(Theme.accent)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct SecondaryLabel: View {
    @ObservedObject private var ui = UIState.shared
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity).padding(.vertical, 14)
            .foregroundColor(Theme.ink)
            .background(Theme.ink.opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

struct ChipLabel: View {
    @ObservedObject private var ui = UIState.shared
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.footnote.weight(.semibold))
            .foregroundColor(Theme.ink)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Theme.ink.opacity(0.12))
            .clipShape(Capsule())
    }
}

/// The app mark: the gold crescent on its indigo tile.
struct AppMark: View {
    var size: CGFloat = 46
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: "2a3a86"), Color(hex: "14204f"), Color(hex: "080d20")],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Image("AppLogo").resizable().scaledToFit()
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
    }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct PulseRings: View {
    @ObservedObject private var ui = UIState.shared
    @State private var on = false
    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .stroke(Theme.accent.opacity(0.55), lineWidth: 2)
                    .frame(width: 120, height: 120)
                    .scaleEffect(on ? 2.6 : 0.8)
                    .opacity(on ? 0 : 0.8)
                    .animation(.easeOut(duration: 2.4).repeatForever(autoreverses: false).delay(Double(i) * 0.8), value: on)
            }
        }
        .allowsHitTesting(false)
        .onAppear { on = true }
    }
}

/// Full-screen overlay that opens as a growing circle over the sky.
struct Reveal<Content: View>: View {
    @State private var shown = false
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        GeometryReader { g in
            let d = hypot(g.size.width, g.size.height) * 2.1
            ZStack {
                SkyBackground()
                content
            }
            .frame(width: g.size.width, height: g.size.height)
            .mask(
                Circle()
                    .frame(width: d, height: d)
                    .scaleEffect(shown ? 1 : 0.001)
                    .position(x: g.size.width / 2, y: g.size.height * 0.6)
            )
        }
        .ignoresSafeArea()
        .onAppear { withAnimation(.easeOut(duration: 0.85)) { shown = true } }
    }
}

func timeText(_ d: Date, tz: TimeZone) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "ar_SA@numbers=latn")
    f.timeZone = tz
    f.dateFormat = "h:mm a"
    return f.string(from: d)
}
