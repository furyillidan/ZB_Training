import UIKit

/// 📘 四個分頁在 Main.storyboard 用 Storyboard Reference 連到各自的 storyboard，
///    不用像舊版在程式裡一個一個 addChildViewController。
final class MainTabBarController: UITabBarController {
    // 一般畫面只有直向；直播間是全螢幕 present，會用它自己的設定
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }
}
