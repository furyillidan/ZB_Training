import Foundation

struct ChatMessage: Sendable, Equatable {
    enum Kind: Sendable { case system, viewer, me }

    let kind: Kind
    let sender: String
    let text: String

    static let maxLength = 50

    /// 使用者打的字：去掉頭尾空白、太長就截斷；沒內容回傳 nil
    static func mine(_ input: String) -> ChatMessage? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        return ChatMessage(kind: .me, sender: "我", text: String(text.prefix(maxLength)))
    }
}

/// 示範聊天室：隔一小段時間冒出一則訊息。
/// 📘 AsyncStream 把「陸續來的東西」包成 `for await` 可以跑的迴圈。
///    之後換成 WebSocket，也是把收到的訊息 yield 進來，畫面不用改。
enum ChatFeed {
    private static let names = ["小松鼠", "阿宏", "夜貓子", "Mia", "珍奶不加冰", "路過的人", "Leo", "豆漿"]
    private static let texts = ["來了來了", "這場好精彩", "哈哈哈哈", "主播加油！", "第一次來，請多指教",
                                "畫質很清楚", "這招太強了吧", "晚安～明天見", "剛剛發生什麼事？", "+1"]

    static func messages() -> AsyncStream<ChatMessage> {
        AsyncStream { continuation in
            let task = Task {
                continuation.yield(ChatMessage(kind: .system, sender: "系統", text: "這是示範聊天室，訊息由 App 自動產生"))
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(Int.random(in: 600...1_800)))
                    guard !Task.isCancelled, let name = names.randomElement(), let text = texts.randomElement() else { break }
                    continuation.yield(ChatMessage(kind: .viewer, sender: name, text: text))
                }
                continuation.finish()
            }
            // 離開直播間時迴圈被取消，這裡跟著停
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
