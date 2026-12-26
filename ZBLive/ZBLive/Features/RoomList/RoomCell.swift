import UIKit

final class RoomCell: UICollectionViewCell {
    static let reuseID = "RoomCell"
    static var nib: UINib { UINib(nibName: "RoomCell", bundle: nil) }

    @IBOutlet private weak var coverView: CoverView!
    @IBOutlet private weak var viewersLabel: UILabel!
    @IBOutlet private weak var titleLabel: UILabel!
    @IBOutlet private weak var streamerLabel: UILabel!

    override func awakeFromNib() {
        super.awakeFromNib()
        coverView.layer.cornerRadius = 10
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    func show(_ room: Room) {
        coverView.show(room)
        viewersLabel.text = "\(ViewerCount.text(room.viewers)) 人在看"
        titleLabel.text = room.title
        streamerLabel.text = "\(room.streamer) · \(room.city)"
        accessibilityLabel = "\(room.title)，\(room.streamer)，\(ViewerCount.text(room.viewers)) 人在看"
    }
}
