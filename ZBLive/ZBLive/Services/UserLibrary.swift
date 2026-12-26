import Foundation

/// 使用者自己的東西：追蹤、觀看紀錄、要不要顯示彈幕。存在 UserDefaults。
@MainActor
final class UserLibrary {
    static let shared = UserLibrary()

    static let historyLimit = 50

    private enum Key {
        static let followed = "followedRoomIDs"
        static let history = "historyRoomIDs"
        static let danmakuHidden = "danmakuHidden"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// 最近追蹤的排前面
    private(set) var followedIDs: [String] {
        get { defaults.stringArray(forKey: Key.followed) ?? [] }
        set { defaults.set(newValue, forKey: Key.followed) }
    }

    /// 最近看的排前面
    private(set) var historyIDs: [String] {
        get { defaults.stringArray(forKey: Key.history) ?? [] }
        set { defaults.set(newValue, forKey: Key.history) }
    }

    var isDanmakuVisible: Bool {
        get { !defaults.bool(forKey: Key.danmakuHidden) }
        set { defaults.set(!newValue, forKey: Key.danmakuHidden) }
    }

    func isFollowing(_ id: String) -> Bool {
        followedIDs.contains(id)
    }

    func toggleFollow(_ id: String) {
        if isFollowing(id) {
            followedIDs.removeAll { $0 == id }
        } else {
            followedIDs.insert(id, at: 0)
        }
    }

    func recordVisit(_ id: String) {
        let others = historyIDs.filter { $0 != id }
        historyIDs = Array(([id] + others).prefix(Self.historyLimit))
    }

    func clearHistory() {
        historyIDs = []
    }
}
