import SwiftUI

struct AzkarView: View {
    @ObservedObject private var ui = UIState.shared
    @State private var appeared = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 14) {
                PageHeader("أذكار بعد الصلاة")
                ForEach(Array(duaLines.enumerated()), id: \.offset) { item in
                    Card {
                        Text(item.element)
                            .font(.custom("Geeza Pro", size: 21)).lineSpacing(9)
                            .multilineTextAlignment(.center)
                            .foregroundColor(Theme.ink)
                            .frame(maxWidth: .infinity)
                    }
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 18)
                    .animation(.spring(response: 0.55, dampingFraction: 0.82).delay(0.08 * Double(item.offset)), value: appeared)
                }
                Text("تأكد من النص من مصحفك وكتب الأذكار.").font(.footnote).foregroundColor(Theme.ink2)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .onAppear { appeared = true }
    }
}
