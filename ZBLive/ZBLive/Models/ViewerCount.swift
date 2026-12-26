import Foundation

enum ViewerCount {
    /// 999 → "999"，12345 → "1.2萬"。
    /// 舊版從 1000 就除以 10000 取整數，1000～9999 人會變成「0萬」。
    static func text(_ count: Int) -> String {
        guard count >= 10_000 else { return "\(max(0, count))" }
        // 無條件捨去到小數一位，不把人數說多
        let tenths = count / 1_000
        return tenths % 10 == 0 ? "\(tenths / 10)萬" : "\(tenths / 10).\(tenths % 10)萬"
    }
}
