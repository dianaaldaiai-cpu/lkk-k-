import SwiftUI
import UIKit

extension Color {
    init(hex: String) {
        var h = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        if h.count != 6 { h = "e8bb5c" }
        var v: UInt64 = 0
        Scanner(string: h).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255)
    }
}

struct VideoItem: Identifiable, Equatable {
    let title: String
    let id: String
}

/// Everything the interface reads. Local settings fill it; the LAN server overrides it while reachable.
final class UIState: ObservableObject {
    static let shared = UIState()
    static let swatches = ["#e8bb5c", "#7fd8cc", "#ff8a7a", "#8ab4ff", "#c59bff", "#a6e36b"]
    private let ud = UserDefaults.standard

    /// "" = automatic colours that follow the time of day.
    @Published var accentHex = ""
    @Published var cardAlpha = 0.36
    @Published var barAlpha = 0.62
    @Published var title = "صلّ يا حلو"
    @Published var banner = ""
    @Published var showVerse = true
    @Published var showAzkar = true
    @Published var tasbih = false
    @Published var videos = false
    @Published var videoLinks: [VideoItem] = []
    @Published var maintenance = false
    @Published var maintMsg = ""
    @Published var pingId = 0
    @Published var pingMsg = ""
    @Published var online = false
    /// Current prayer period; drives the sky and every colour.
    @Published var phase: Phase = .night
    @Published var server: String { didSet { ud.set(server, forKey: "server") } }

    /// A colour the user (or the server) picked on purpose; nil means follow the sky palette.
    var accentUser: Color? { accentHex.isEmpty ? nil : Color(hex: accentHex) }

    private init() {
        server = UserDefaults.standard.string(forKey: "server") ?? ""
        applyLocal()
    }

    func applyLocal() {
        accentHex = ud.string(forKey: "accent") ?? ""
        cardAlpha = ud.object(forKey: "card") as? Double ?? 0.36
        barAlpha = ud.object(forKey: "bar") as? Double ?? 0.62
        title = "صلّ يا حلو"; banner = ""
        showVerse = true; showAzkar = true
        tasbih = ud.bool(forKey: "tasbih")   // remembered from the last time the server was reachable
        videos = ud.bool(forKey: "videos")
        videoLinks = Self.parseVideos(ud.array(forKey: "videoLinks") as? [[String: String]] ?? [])
        maintenance = false; maintMsg = ""
    }

    static func parseVideos(_ raw: [[String: String]]) -> [VideoItem] {
        raw.compactMap { d in
            guard let id = d["id"], id.count == 11 else { return nil }
            return VideoItem(title: d["title"] ?? "فيديو", id: id)
        }
    }

    func setAccent(_ h: String) { ud.set(h, forKey: "accent"); if !online { accentHex = h } }
    func setBar(_ v: Double) { ud.set(v, forKey: "bar"); if !online { barAlpha = v } }
    func setCard(_ v: Double) { ud.set(v, forKey: "card"); if !online { cardAlpha = v } }
    func reset() {
        ["accent", "bar", "card"].forEach { ud.removeObject(forKey: $0) }
        if !online { applyLocal() }
    }

    /// Returns a message when the admin pressed "send alert now" since we last looked.
    func takePing() -> String? {
        let last = ud.object(forKey: "lastPing") as? Int ?? -1
        ud.set(pingId, forKey: "lastPing")
        if last >= 0 && pingId > last { return pingMsg.isEmpty ? "تنبيه من صاحب التطبيق" : pingMsg }
        return nil
    }

    /// One poll of http://<server>/config.json. Fails quietly and falls back to local settings.
    @MainActor func poll() async {
        let addr = server.trimmingCharacters(in: .whitespaces)
        if addr.isEmpty { if online { online = false; applyLocal() }; return }
        let dev = UIDevice.current.name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "iPhone"
        guard let url = URL(string: "http://\(addr)/config.json?dev=\(dev)") else { return }
        var req = URLRequest(url: url)
        req.timeoutInterval = 3
        req.cachePolicy = .reloadIgnoringLocalCacheData
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard (resp as? HTTPURLResponse)?.statusCode == 200,
                  let j = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw URLError(.badServerResponse) }
            online = true
            applyLocal()
            if let v = j["accent"] as? String, !v.isEmpty { accentHex = v }
            if let v = j["cardAlpha"] as? Double { cardAlpha = min(0.9, max(0.14, v)) }
            if let v = j["barAlpha"] as? Double { barAlpha = min(0.95, max(0.2, v)) }
            if let v = j["appTitle"] as? String, !v.isEmpty { title = v }
            banner = j["banner"] as? String ?? ""
            showVerse = j["showVerse"] as? Bool ?? true
            showAzkar = j["showAzkar"] as? Bool ?? true
            if let v = j["tasbih"] as? Bool { tasbih = v; ud.set(v, forKey: "tasbih") }
            videos = j["videos"] as? Bool ?? false
            let rawV = (j["videoLinks"] as? [[String: Any]] ?? []).map { ["title": $0["title"] as? String ?? "فيديو", "id": $0["id"] as? String ?? ""] }
            videoLinks = Self.parseVideos(rawV)
            ud.set(videos, forKey: "videos"); ud.set(rawV, forKey: "videoLinks")
            maintenance = j["maintenance"] as? Bool ?? false
            maintMsg = j["maintenanceMessage"] as? String ?? ""
            pingMsg = j["pingMessage"] as? String ?? ""
            pingId = j["pingId"] as? Int ?? 0
        } catch {
            if online { online = false; applyLocal() }
        }
    }
}
