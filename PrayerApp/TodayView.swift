import SwiftUI

struct TodayView: View {
    @ObservedObject private var ui = UIState.shared
    @EnvironmentObject var store: AppStore
    @State private var verseIndex = 0

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let now = ctx.date
            let st = store.state(at: now)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    header(now)
                    HeroView(st: st, now: now)
                    if !ui.banner.isEmpty {
                        Card { Text(ui.banner).foregroundColor(Theme.accent) }
                    }
                    if ui.showVerse { verseCard(st, now) }
                    sectionTitle("مواقيت اليوم")
                    TimesRow(st: st, now: now)
                        .padding(.horizontal, -16)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
        }
    }

    private func sectionTitle(_ t: String) -> some View {
        Text(t).font(.system(size: 17, weight: .bold)).foregroundColor(Theme.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func header(_ now: Date) -> some View {
        HStack(alignment: .center, spacing: 12) {
            AppMark(size: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(ui.title).font(.system(size: 22, weight: .bold)).foregroundColor(Theme.ink)
                Text(hijri(now)).font(.footnote).foregroundColor(Theme.ink2)
            }
            Spacer()
            ChipLabel(store.place.name)
        }
    }

    private func hijri(_ d: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .islamicUmmAlQura)
        f.locale = Locale(identifier: "ar_SA@numbers=latn")
        f.dateFormat = "EEEE، d MMMM y"
        return f.string(from: d)
    }

    private func verseCard(_ st: PrayerState, _ now: Date) -> some View {
        let key: String = {
            if let c = st.current, now.timeIntervalSince(c.at) < 90 * 60 { return c.prayer.rawValue }
            return st.next.prayer.rawValue
        }()
        var list = allVerses.filter { $0.tags.contains(key) && $0.text.count < 150 }
        if list.isEmpty { list = allVerses.filter { $0.text.count < 150 } }
        if Calendar.current.component(.weekday, from: now) == 6 {
            list.insert(Verse(surah: "الكهف", ayah: "سورة كاملة", text: "", why: "اليوم جمعة، والسنة قراءة سورة الكهف فيه.", tags: []), at: 0)
        }
        let v = list[verseIndex % max(1, list.count)]
        return Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("اقرأ الحين").font(.system(size: 17, weight: .bold)).foregroundColor(Theme.ink)
                    Spacer()
                    Button { withAnimation(.easeInOut(duration: 0.3)) { verseIndex += 1 } } label: { ChipLabel("غيرها") }
                }
                Text("سورة \(v.surah) • \(v.ayah)").font(.footnote.weight(.semibold)).foregroundColor(Theme.accent)
                Text(v.text.isEmpty ? "اقرأها كاملة من مصحفك" : v.text)
                    .font(.custom("Geeza Pro", size: 22)).lineSpacing(10).foregroundColor(Theme.ink)
                Text(v.why).font(.footnote).foregroundColor(Theme.ink2)
            }
            .id(verseIndex)
            .transition(.opacity)
        }
    }
}

/// Horizontal strip of today's times. The coming prayer is larger and highlighted.
struct TimesRow: View {
    @ObservedObject private var ui = UIState.shared
    @EnvironmentObject var store: AppStore
    let st: PrayerState
    let now: Date

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(st.today) { e in
                        TimeCard(e: e,
                                 isNext: st.next.id == e.id,
                                 passed: e.at <= now,
                                 done: store.done.contains(e.id),
                                 time: timeText(e.at, tz: store.tz)) {
                            if store.done.contains(e.id) { store.done.remove(e.id) } else { store.markDone(e.id) }
                        }
                        .id(e.id)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .onAppear { scroll(proxy, animated: false) }
            .onChange(of: st.next.id) { _ in scroll(proxy, animated: true) }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, animated: Bool) {
        let target = st.today.contains(where: { $0.id == st.next.id }) ? st.next.id : (st.today.last?.id ?? "")
        DispatchQueue.main.async {
            if animated { withAnimation(.easeInOut(duration: 0.5)) { proxy.scrollTo(target, anchor: .center) } }
            else { proxy.scrollTo(target, anchor: .center) }
        }
    }
}

private struct TimeCard: View {
    @ObservedObject private var ui = UIState.shared
    let e: PrayerEvent
    let isNext: Bool
    let passed: Bool
    let done: Bool
    let time: String
    let toggle: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            Text(e.prayer.name).font(.system(size: 16, weight: .bold))
                .foregroundColor(isNext ? Theme.accent : Theme.ink)
            Text(time).font(.system(size: 14).monospacedDigit()).foregroundColor(Theme.ink2)
            if e.prayer.isPrayer && passed {
                Button(action: toggle) {
                    Text(done ? "✓ صليت" : "صليت؟").font(.caption.bold())
                        .foregroundColor(done ? Theme.onAccent : Theme.ink)
                        .frame(maxWidth: .infinity).padding(.vertical, 5)
                        .background(done ? Theme.ok : Theme.ink.opacity(0.12))
                        .clipShape(Capsule())
                }
            } else if isNext {
                Text("الجاية").font(.caption.bold()).foregroundColor(Theme.onAccent)
                    .frame(maxWidth: .infinity).padding(.vertical, 5)
                    .background(Theme.accent).clipShape(Capsule())
            } else {
                Color.clear.frame(height: 24)
            }
        }
        .padding(12)
        .frame(width: 112)
        .background(ZStack {
            Rectangle().fill(.ultraThinMaterial)
            Rectangle().fill(isNext ? Theme.accent.opacity(0.22) : Theme.card)
        })
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
            .stroke(isNext ? Theme.accent : Theme.line, lineWidth: isNext ? 1.5 : 1))
        .scaleEffect(isNext ? 1.06 : 0.95)
        .opacity(isNext ? 1 : 0.85)
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: isNext)
    }
}
