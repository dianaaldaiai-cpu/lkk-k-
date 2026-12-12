import SwiftUI

struct SettingsView: View {
    @ObservedObject private var ui = UIState.shared
    @EnvironmentObject var store: AppStore
    @StateObject private var loc = LocationService()
    @State private var lat = ""
    @State private var lng = ""
    @State private var msg = ""

    private func fieldBox(_ s: String, _ b: Binding<String>) -> some View {
        TextField(s, text: b)
            .keyboardType(.numbersAndPunctuation)
            .foregroundColor(Theme.ink)
            .padding(12)
            .background(Theme.ink.opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func title(_ t: String) -> some View {
        Text(t).font(.system(size: 17, weight: .bold)).foregroundColor(Theme.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                PageHeader("الإعدادات")

                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        title("الواجهة")
                        if ui.online {
                            Text("خادم الشبكة يتحكم بالواجهة الحين. إعداداتك ترجع لما تطلع من الشبكة.")
                                .font(.footnote).foregroundColor(Theme.ok)
                        }
                        Text("لون التمييز").font(.footnote).foregroundColor(Theme.ink2)
                        HStack(spacing: 12) {
                            Button { UIState.shared.setAccent("") } label: {
                                Text("تلقائي").font(.system(size: 12, weight: .bold))
                                    .foregroundColor(Theme.ink)
                                    .frame(height: 34).padding(.horizontal, 10)
                                    .background(Theme.ink.opacity(0.12)).clipShape(Capsule())
                                    .overlay(Capsule().stroke(Theme.ink, lineWidth: ui.accentHex.isEmpty ? 2 : 0))
                            }
                            ForEach(UIState.swatches, id: \.self) { h in
                                Circle().fill(Color(hex: h)).frame(width: 34, height: 34)
                                    .overlay(Circle().stroke(Theme.ink, lineWidth: ui.accentHex == h ? 3 : 0))
                                    .onTapGesture { UIState.shared.setAccent(h) }
                            }
                        }
                        VStack(alignment: .leading) {
                            Text("شفافية البار \(Int(ui.barAlpha * 100))%").font(.footnote).foregroundColor(Theme.ink2)
                            Slider(value: Binding(get: { ui.barAlpha }, set: { UIState.shared.setBar($0) }), in: 0.2...0.95)
                                .accentColor(Theme.accent)
                        }
                        VStack(alignment: .leading) {
                            Text("شفافية البطاقات \(Int(ui.cardAlpha * 100))%").font(.footnote).foregroundColor(Theme.ink2)
                            Slider(value: Binding(get: { ui.cardAlpha }, set: { UIState.shared.setCard($0) }), in: 0.14...0.9)
                                .accentColor(Theme.accent)
                        }
                        TextField("خادم الشبكة (مثال 192.168.1.20:8787)", text: $ui.server)
                            .keyboardType(.numbersAndPunctuation).autocapitalization(.none).disableAutocorrection(true)
                            .foregroundColor(Theme.ink)
                            .padding(12).background(Theme.ink.opacity(0.10))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        Text(ui.online ? "متصل بالخادم" : (ui.server.isEmpty ? "اتركه فاضي إذا ما عندك خادم" : "غير متصل"))
                            .font(.footnote).foregroundColor(ui.online ? Theme.ok : Theme.ink2)
                        Button { UIState.shared.reset() } label: { SecondaryLabel("رجّع الإعدادات الافتراضية") }
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        title("موقعك")
                        Text(store.place.name).foregroundColor(Theme.accent).font(.headline)
                        Button { loc.request() } label: { PrimaryLabel("حدد موقعي") }.buttonStyle(PressStyle())
                        if !loc.message.isEmpty { Text(loc.message).font(.footnote).foregroundColor(Theme.accent) }
                        fieldBox("خط العرض (مثال 31.95)", $lat)
                        fieldBox("خط الطول (مثال 35.93)", $lng)
                        Button {
                            if let a = Double(lat), let b = Double(lng), abs(a) <= 66, abs(b) <= 180 {
                                store.place = Place(lat: a, lng: b, name: "موقعي"); msg = "تم تطبيق موقعك."
                            } else { msg = "اكتب خط عرض بين -66 و 66، وخط طول بين -180 و 180." }
                        } label: { SecondaryLabel("طبّق إحداثياتي") }
                        if !msg.isEmpty { Text(msg).font(.footnote).foregroundColor(Theme.accent) }
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        title("طريقة الحساب")
                        ForEach(Method.allCases) { m in
                            Button { withAnimation(.easeInOut(duration: 0.2)) { store.method = m } } label: {
                                HStack {
                                    Text(m.title).foregroundColor(Theme.ink).font(.subheadline)
                                    Spacer()
                                    Image(systemName: store.method == m ? "checkmark.circle.fill" : "circle")
                                        .foregroundColor(store.method == m ? Theme.accent : Theme.ink2)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        title("تعديل الأوقات بالدقائق")
                        ForEach([Prayer.fajr, .dhuhr, .asr, .maghrib, .isha]) { p in
                            Stepper(value: Binding(get: { store.offsets[p.rawValue] ?? 0 },
                                                   set: { store.offsets[p.rawValue] = $0 }), in: -30...30) {
                                HStack {
                                    Text(p.name).foregroundColor(Theme.ink)
                                    Spacer()
                                    Text("\(store.offsets[p.rawValue] ?? 0) د").foregroundColor(Theme.ink2)
                                }
                            }
                        }
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        title("التنبيهات")
                        Button { Notifier.shared.requestPermission { _ in store.reschedule() } } label: { PrimaryLabel("فعّل الإشعارات") }
                            .buttonStyle(PressStyle())
                        Button { Notifier.shared.sendTest() } label: { SecondaryLabel("جرّب إشعار بعد 5 ثواني") }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .onAppear {
            loc.onPlace = { store.place = $0 }
            lat = String(format: "%.4f", store.place.lat); lng = String(format: "%.4f", store.place.lng)
        }
        .onChange(of: store.place) { p in lat = String(format: "%.4f", p.lat); lng = String(format: "%.4f", p.lng) }
    }
}
