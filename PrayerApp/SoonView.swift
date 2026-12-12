import SwiftUI
import UIKit
import WebKit

/// The fourth tab. Teaser while the feature is off; a working tasbih once the admin switches it on.
struct SoonView: View {
    @ObservedObject private var ui = UIState.shared
    var body: some View {
        if ui.videos && ui.tasbih { SoonBoth() }
        else if ui.videos { VideoView() }
        else if ui.tasbih { TasbihView() }
        else { SoonTeaser() }
    }
}

struct SoonTeaser: View {
    @ObservedObject private var ui = UIState.shared
    @State private var flip = false
    @State private var float = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                PageHeader("قريبًا")
                ZStack {
                    PulseRings()
                    Circle()
                        .fill(Theme.card)
                        .background(Circle().fill(.ultraThinMaterial))
                        .overlay(Circle().stroke(Theme.line))
                        .frame(width: 128, height: 128)
                    Image(systemName: "hourglass")
                        .font(.system(size: 54, weight: .semibold))
                        .foregroundColor(Theme.accent)
                        .rotationEffect(.degrees(flip ? 180 : 0))
                }
                .frame(height: 280)
                .offset(y: float ? -6 : 6)

                Text("ميزة جديدة قريبًا إن شاء الله")
                    .font(.system(size: 26, weight: .bold))
                    .multilineTextAlignment(.center)
                    .foregroundColor(Theme.ink)
                Text("نجهّز لك شي حلو، ترقّبه.")
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .foregroundColor(Theme.ink2)
                    .padding(.horizontal, 12)
                Text("ترقّبها")
                    .font(.footnote.weight(.bold))
                    .foregroundColor(Theme.onAccent)
                    .padding(.horizontal, 18).padding(.vertical, 8)
                    .background(Theme.accent)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { flip = true }
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) { float = true }
        }
    }
}

struct TasbihView: View {
    @ObservedObject private var ui = UIState.shared
    @AppStorage("tasbihCount") private var count = 0
    @AppStorage("tasbihTarget") private var target = 33
    private let words = ["سُبْحَانَ اللَّهِ", "الْحَمْدُ لِلَّهِ", "اللَّهُ أَكْبَرُ"]
    private let targets: [(Int, String)] = [(33, "33"), (99, "99"), (0, "∞")]

    private var cycle: Int { target > 0 ? target : 33 }
    private var word: String { words[(max(0, count - 1) / 33) % 3] }
    private var progress: Double {
        let m = count % cycle
        if count > 0 && m == 0 { return 1 }
        return Double(m) / Double(cycle)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                PageHeader("المسبحة")
                Text(word)
                    .font(.custom("Geeza Pro", size: 32))
                    .foregroundColor(Theme.accent)
                    .id(word)
                    .transition(.opacity)
                    .animation(.easeInOut(duration: 0.3), value: word)

                Button(action: tap) {
                    ZStack {
                        Circle().fill(Theme.card)
                            .background(Circle().fill(.ultraThinMaterial))
                        Circle().stroke(Theme.ink.opacity(0.12), lineWidth: 12)
                        Circle().trim(from: 0, to: progress)
                            .stroke(Theme.accent, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: progress)
                        VStack(spacing: 2) {
                            Text("\(count)")
                                .font(.system(size: 68, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundColor(Theme.ink)
                            Text(target > 0 ? "من \(target)" : "بدون حد")
                                .font(.footnote).foregroundColor(Theme.ink2)
                        }
                    }
                    .frame(width: 250, height: 250)
                    .overlay(Circle().stroke(Theme.line))
                }
                .buttonStyle(PressStyle())

                HStack(spacing: 10) {
                    ForEach(targets, id: \.0) { t in
                        Button { withAnimation(.easeInOut(duration: 0.25)) { target = t.0 } } label: {
                            Text(t.1).font(.headline)
                                .frame(maxWidth: .infinity).padding(.vertical, 12)
                                .foregroundColor(target == t.0 ? Theme.onAccent : Theme.ink)
                                .background(target == t.0 ? Theme.accent : Theme.ink.opacity(0.10))
                                .clipShape(Capsule())
                        }
                    }
                }
                Button { withAnimation { count = 0 } } label: { SecondaryLabel("صفّر العدّاد") }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
        }
    }

    private func tap() {
        count += 1
        if target > 0 && count % target == 0 {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } else {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }
}

struct SoonBoth: View {
    @ObservedObject private var ui = UIState.shared
    @State private var sub = 0
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                ForEach([(0, "الفيديو"), (1, "المسبحة")], id: \.0) { t in
                    Button { withAnimation(.easeInOut(duration: 0.25)) { sub = t.0 } } label: {
                        Text(t.1).font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16).padding(.vertical, 8)
                            .foregroundColor(sub == t.0 ? Theme.onAccent : Theme.ink)
                            .background(sub == t.0 ? Theme.accent : Theme.ink.opacity(0.12))
                            .clipShape(Capsule())
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 16).padding(.top, 8)
            if sub == 0 { VideoView() } else { TasbihView() }
        }
    }
}


struct YouTubePlayer: UIViewRepresentable {
    let id: String

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        let w = WKWebView(frame: .zero, configuration: cfg)
        w.isOpaque = false
        w.backgroundColor = .black
        w.scrollView.isScrollEnabled = false
        return w
    }

    func updateUIView(_ w: WKWebView, context: Context) {
        guard context.coordinator.loaded != id else { return }
        context.coordinator.loaded = id
        let html = "<html><body style='margin:0;background:#000'><iframe width='100%' height='100%' style='border:0;position:absolute;inset:0' src='https://www.youtube.com/embed/\(id)?playsinline=1&rel=0&autoplay=1' allow='autoplay; encrypted-media; picture-in-picture; fullscreen' allowfullscreen></iframe></body></html>"
        w.loadHTMLString(html, baseURL: URL(string: "https://salah.app/"))
    }

    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator { var loaded = "" }
}

struct VideoView: View {
    @ObservedObject private var ui = UIState.shared
    @State private var cur: VideoItem?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 12) {
                PageHeader("الفيديو")
                if let c = cur {
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(c.title).font(.system(size: 16, weight: .bold)).foregroundColor(Theme.ink)
                            YouTubePlayer(id: c.id)
                                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            Button { cur = nil } label: { SecondaryLabel("إغلاق") }
                        }
                    }
                }
                if ui.videoLinks.isEmpty {
                    Card { Text("ما فيه فيديوهات بعد.").foregroundColor(Theme.ink2) }
                } else {
                    ForEach(ui.videoLinks) { v in
                        Button { withAnimation { cur = v } } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "play.rectangle").font(.system(size: 22)).foregroundColor(Theme.accent)
                                Text(v.title).font(.system(size: 16, weight: cur == v ? .bold : .regular))
                                    .foregroundColor(Theme.ink).frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(16)
                            .background(ZStack {
                                Rectangle().fill(.ultraThinMaterial)
                                Rectangle().fill(cur == v ? Theme.accent.opacity(0.22) : Theme.card)
                            })
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(cur == v ? Theme.accent : Theme.line))
                        }
                    }
                }
            }
            .padding(.horizontal, 16).padding(.top, 8)
        }
    }
}
