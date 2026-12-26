import UIKit

/// 輪播的大圖
final class BannerCell: UICollectionViewCell {
    static let reuseID = "BannerCell"

    @IBOutlet private weak var coverView: CoverView!
    @IBOutlet private weak var titleLabel: UILabel!
    @IBOutlet private weak var streamerLabel: UILabel!

    override func awakeFromNib() {
        super.awakeFromNib()
        coverView.layer.cornerRadius = 14
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    func show(_ room: Room) {
        coverView.show(room)
        titleLabel.text = room.title
        streamerLabel.text = "\(room.streamer) · \(ViewerCount.text(room.viewers)) 人在看"
        accessibilityLabel = "精選，\(room.title)，\(room.streamer)"
    }
}

/// 圓形的分類圖示
final class CategoryCell: UICollectionViewCell {
    static let reuseID = "CategoryCell"

    @IBOutlet private weak var iconView: UIImageView!
    @IBOutlet private weak var nameLabel: UILabel!

    override func awakeFromNib() {
        super.awakeFromNib()
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    func show(_ category: LiveCategory) {
        iconView.image = UIImage(systemName: category.symbol)
        nameLabel.text = category.name
        accessibilityLabel = "分類，\(category.name)"
    }
}

/// 每一組上面的標題＋「更多」
final class SectionHeaderView: UICollectionReusableView {
    static let reuseID = "SectionHeaderView"

    @IBOutlet private weak var iconView: UIImageView!
    @IBOutlet private weak var titleLabel: UILabel!
    @IBOutlet private weak var moreButton: UIButton!

    private var onMore: (() -> Void)?

    func show(_ category: LiveCategory, onMore: @escaping () -> Void) {
        iconView.image = UIImage(systemName: category.symbol)
        titleLabel.text = category.name
        moreButton.accessibilityLabel = "更多\(category.name)"
        self.onMore = onMore
    }

    @IBAction private func moreTapped(_ sender: UIButton) {
        onMore?()
    }
}
