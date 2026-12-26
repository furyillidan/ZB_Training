import Foundation

/// 開播要用的三個欄位。推流網址和金鑰由直播平台或自己的伺服器提供。
struct BroadcastSettings: Equatable, Sendable {
    /// 例如 rtmp://my-mac.local/live
    var ingestURL = ""
    /// 誰拿到都能用你的名義開播，所以存在鑰匙圈
    var streamKey = ""
    /// 觀眾看的 HLS 網址，可以不填
    var playbackURL = ""

    enum Problem: Error, Equatable {
        case ingestURL, streamKey, playbackURL

        var message: String {
            switch self {
            case .ingestURL: "推流網址要像 rtmp://主機/live 或 rtmps://主機/live"
            case .streamKey: "請填串流金鑰"
            case .playbackURL: "觀看網址要是 http 或 https 開頭"
            }
        }
    }

    /// 去掉複製貼上時多出來的空白
    var trimmed: BroadcastSettings {
        func trim(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
        return .init(ingestURL: trim(ingestURL), streamKey: trim(streamKey), playbackURL: trim(playbackURL))
    }

    /// 第一個有問題的欄位；都沒問題回傳 nil
    var problem: Problem? {
        guard let ingest = URLComponents(string: ingestURL),
              ["rtmp", "rtmps"].contains(ingest.scheme?.lowercased() ?? ""),
              !(ingest.host ?? "").isEmpty,
              ingest.path.count > 1
        else { return .ingestURL }
        if streamKey.isEmpty { return .streamKey }
        if !playbackURL.isEmpty, playback == nil { return .playbackURL }
        return nil
    }

    var playback: URL? {
        guard let url = URL(string: playbackURL),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              !(url.host ?? "").isEmpty
        else { return nil }
        return url
    }
}

/// 開播了多久：65 → "01:05"，3725 → "1:02:05"
enum LiveDuration {
    static func text(_ seconds: Int) -> String {
        let total = max(0, seconds)
        let (hours, minutes, rest) = (total / 3600, total / 60 % 60, total % 60)
        func two(_ number: Int) -> String { number < 10 ? "0\(number)" : "\(number)" }
        return hours > 0 ? "\(hours):\(two(minutes)):\(two(rest))" : "\(two(minutes)):\(two(rest))"
    }
}
