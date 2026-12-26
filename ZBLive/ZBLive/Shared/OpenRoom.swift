import UIKit

extension UIViewController {
    /// 打開直播間。每個列表都用這一個。
    func openRoom(_ room: Room) {
        // 📘 creator 版本的 instantiate（iOS 13+）：storyboard 的畫面也能用自訂的 init，
        //    `room` 就可以是 let，不用宣告成 Optional 再事後塞值。
        let storyboard = UIStoryboard(name: "Room", bundle: nil)
        let roomViewController = storyboard.instantiateInitialViewController { coder in
            RoomViewController(coder: coder, room: room)
        }
        guard let roomViewController else { return }
        roomViewController.modalPresentationStyle = .fullScreen

        // 搜尋中時，畫面上面已經蓋了一層 UISearchController，要從最上面那層打開
        var top: UIViewController = self
        while let next = top.presentedViewController { top = next }
        top.present(roomViewController, animated: true)
    }
}
