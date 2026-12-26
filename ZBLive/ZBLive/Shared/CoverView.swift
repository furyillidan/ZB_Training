import UIKit

/// 直播間封面：漸層＋圖示。示範資料沒有真的圖片，顏色由房間 id 決定。
final class CoverView: UIView {
    // 📘 換掉 UIView 背後的 layer 種類，漸層就會自動跟著 view 的大小走
    override class var layerClass: AnyClass { CAGradientLayer.self }

    private let iconView = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setUp()
    }

    // 從 storyboard／xib 建立時走這裡
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setUp()
    }

    func show(_ room: Room) {
        iconView.image = UIImage(systemName: room.symbol)

        // hashValue 每次開 App 都不一樣，所以自己算一個固定的數字
        let seed = room.id.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 360 }
        let hue = CGFloat(seed) / 360
        let end = (hue + 0.12).truncatingRemainder(dividingBy: 1)
        (layer as? CAGradientLayer)?.colors = [
            UIColor(hue: hue, saturation: 0.55, brightness: 0.85, alpha: 1).cgColor,
            UIColor(hue: end, saturation: 0.75, brightness: 0.55, alpha: 1).cgColor,
        ]
    }

    private func setUp() {
        clipsToBounds = true
        if let gradient = layer as? CAGradientLayer {
            gradient.startPoint = CGPoint(x: 0, y: 0)
            gradient.endPoint = CGPoint(x: 1, y: 1)
        }

        iconView.tintColor = UIColor.white.withAlphaComponent(0.85)
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        insertSubview(iconView, at: 0)
        NSLayoutConstraint.activate([
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.heightAnchor.constraint(equalTo: heightAnchor, multiplier: 0.4),
            iconView.widthAnchor.constraint(equalTo: widthAnchor, multiplier: 0.4),
        ])
    }
}
