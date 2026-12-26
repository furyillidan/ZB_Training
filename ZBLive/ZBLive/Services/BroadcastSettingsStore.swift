import Foundation
import Security

/// 網址存 UserDefaults，串流金鑰存鑰匙圈（Keychain）。
/// 📘 UserDefaults 是沒加密的檔案，密碼、金鑰這類東西不要放在裡面。
enum BroadcastSettingsStore {
    private static let ingestKey = "broadcastIngestURL"
    private static let playbackKey = "broadcastPlaybackURL"

    private static var keychainItem: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.inow.zblive.broadcast",
            kSecAttrAccount as String: "streamKey",
        ]
    }

    static func load() -> BroadcastSettings {
        let defaults = UserDefaults.standard
        return BroadcastSettings(
            ingestURL: defaults.string(forKey: ingestKey) ?? "",
            streamKey: loadStreamKey(),
            playbackURL: defaults.string(forKey: playbackKey) ?? "")
    }

    /// 金鑰存不進鑰匙圈時回傳 false
    static func save(_ settings: BroadcastSettings) -> Bool {
        UserDefaults.standard.set(settings.ingestURL, forKey: ingestKey)
        UserDefaults.standard.set(settings.playbackURL, forKey: playbackKey)

        SecItemDelete(keychainItem as CFDictionary)
        var item = keychainItem
        item[kSecValueData as String] = Data(settings.streamKey.utf8)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    private static func loadStreamKey() -> String {
        var query = keychainItem
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
}
