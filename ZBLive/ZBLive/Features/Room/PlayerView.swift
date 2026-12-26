import AVFoundation
import UIKit

/// 顯示影片的 view。📘 AVPlayer 只管播放，畫面要靠 AVPlayerLayer 畫出來。
final class PlayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }

    var player: AVPlayer? {
        get { (layer as? AVPlayerLayer)?.player }
        set { (layer as? AVPlayerLayer)?.player = newValue }
    }
}
