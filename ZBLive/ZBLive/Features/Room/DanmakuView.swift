import UIKit

/// 蓋在影片上，從右邊飛到左邊的彈幕
final class DanmakuView: UIView {
    private static let trackHeight: CGFloat = 28
    private static let topInset: CGFloat = 8

    private var tracks = DanmakuTracks()

    func fire(_ message: ChatMessage) {
        guard !isHidden, bounds.width > 0 else { return }

        let label = UILabel()
        label.text = message.text
        label.font = .systemFont(ofSize: 17, weight: .semibold)
        label.textColor = message.kind == .me ? .systemYellow : .white
        label.layer.shadowColor = UIColor.black.cgColor
        label.layer.shadowOpacity = 0.8
        label.layer.shadowRadius = 2
        label.layer.shadowOffset = .zero
        label.sizeToFit()

        // 只用上半部，不要擋住整個畫面
        let trackCount = max(1, Int(bounds.height * 0.5 / Self.trackHeight))
        guard let track = tracks.claim(
            textWidth: label.bounds.width, trackCount: trackCount, now: ProcessInfo.processInfo.systemUptime)
        else { return }

        label.frame.origin = CGPoint(x: bounds.width, y: Self.topInset + CGFloat(track) * Self.trackHeight)
        addSubview(label)

        let duration = DanmakuTracks.duration(textWidth: label.bounds.width, screenWidth: bounds.width)
        UIView.animate(withDuration: duration, delay: 0, options: .curveLinear) {
            label.frame.origin.x = -label.bounds.width
        } completion: { _ in
            label.removeFromSuperview()
        }
    }

    /// 轉向或關掉彈幕時清空
    func clear() {
        subviews.forEach { $0.removeFromSuperview() }
        tracks = DanmakuTracks()
    }
}
