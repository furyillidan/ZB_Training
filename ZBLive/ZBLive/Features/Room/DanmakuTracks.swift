import Foundation

/// 決定一則彈幕要走哪一條軌道。
/// 每則速度一樣，所以只要前一則的尾巴已經離開右邊界，下一則就不會撞上。
struct DanmakuTracks {
    static let speed: Double = 90 // 每秒幾點
    static let gap: Double = 24

    /// 每條軌道什麼時候空出來
    private var freeAt: [TimeInterval] = []

    /// 沒有空的軌道就回傳 nil（這則不飛，聊天室裡還看得到）
    mutating func claim(textWidth: Double, trackCount: Int, now: TimeInterval) -> Int? {
        while freeAt.count < trackCount { freeAt.append(0) }
        guard let track = freeAt.prefix(trackCount).firstIndex(where: { $0 <= now }) else { return nil }
        freeAt[track] = now + (textWidth + Self.gap) / Self.speed
        return track
    }

    /// 從右邊界外飛到左邊界外要幾秒
    static func duration(textWidth: Double, screenWidth: Double) -> TimeInterval {
        (screenWidth + textWidth) / speed
    }
}
