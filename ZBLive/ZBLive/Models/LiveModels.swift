import Foundation

// 📘 舊專案用 NSObject + setValuesForKeys（KVC）把字典塞進 model：
//    欄位型別不合會直接閃退，還要加 @objcMembers。
//    現在用 struct + Codable，JSON 欄位對不上會丟出錯誤，可以好好處理。

/// 一間直播間（舊版的 AnchorModel）
struct Room: Codable, Hashable, Sendable {
    let id: String
    let title: String
    let streamer: String
    let categoryID: String
    let viewers: Int
    let city: String
    /// 封面上的 SF Symbol 圖示名稱
    let symbol: String
    /// HLS（.m3u8）播放網址
    let streamURL: URL
}

extension Room {
    private static let mineID = "my-live"

    /// 自己開的直播，用設定裡的觀看網址
    static func mine(streamURL: URL) -> Room {
        Room(id: mineID, title: "我的直播", streamer: "我", categoryID: "", viewers: 0,
             city: "", symbol: "video.fill", streamURL: streamURL)
    }

    var isMine: Bool { id == Self.mineID }
}

/// 一個分類，例如「手遊」（舊版的 AnchorGroup）
struct LiveCategory: Codable, Hashable, Sendable {
    let id: String
    let name: String
    let symbol: String
    let channel: Channel
}

/// 首頁上方的分頁
enum Channel: String, Codable, CaseIterable, Sendable {
    case game, entertainment, fun

    var title: String {
        switch self {
        case .game: "遊戲"
        case .entertainment: "娛樂"
        case .fun: "趣玩"
        }
    }
}

/// 「推薦」頁需要的全部資料
struct HomeFeed: Sendable {
    struct Section: Hashable, Sendable {
        let category: LiveCategory
        let rooms: [Room]
    }

    let banners: [Room]
    let sections: [Section]
}

/// 想要哪些直播間
enum RoomQuery: Hashable, Sendable {
    case all
    case channel(Channel)
    case category(String)
    case search(String)
    /// 照著 id 的順序回傳（追蹤、觀看紀錄用）
    case ids([String])
}
