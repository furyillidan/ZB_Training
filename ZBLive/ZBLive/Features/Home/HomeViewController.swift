import UIKit

/// 首頁：上面是分頁標題，下面是可以左右滑的內容。
final class HomeViewController: UIViewController {
    @IBOutlet private weak var titleView: PageTitleView!

    private var pageController: UIPageViewController?
    private var pages: [UIViewController] = []
    private var currentIndex = 0

    // 📘 storyboard 的 Container View 是一條 embed segue，會在 viewDidLoad 之前走到這裡。
    //    舊版自己用 UICollectionView 放子控制器（PageContentView），現在交給 UIPageViewController。
    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        if let pageController = segue.destination as? UIPageViewController {
            self.pageController = pageController
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        let recommend = storyboard?.instantiateViewController(withIdentifier: "Recommend")
        let channels = Channel.allCases.map { channel in
            RoomListViewController.make(source: .query(.channel(channel)), title: channel.title)
        }
        pages = ([recommend] + channels).compactMap { $0 }

        titleView.setTitles(["推薦"] + Channel.allCases.map(\.title))
        titleView.onSelect = { [weak self] index in self?.showPage(index) }

        pageController?.dataSource = self
        pageController?.delegate = self
        if let first = pages.first {
            pageController?.setViewControllers([first], direction: .forward, animated: false)
        }
    }

    private func showPage(_ index: Int) {
        guard index != currentIndex, pages.indices.contains(index) else { return }
        let direction: UIPageViewController.NavigationDirection = index > currentIndex ? .forward : .reverse
        currentIndex = index
        titleView.select(index, animated: true)

        // 換頁動畫還沒跑完又換一次，UIPageViewController 會亂掉，所以先不收點擊
        titleView.isUserInteractionEnabled = false
        pageController?.setViewControllers([pages[index]], direction: direction, animated: true) { [weak self] _ in
            self?.titleView.isUserInteractionEnabled = true
        }
    }
}

extension HomeViewController: UIPageViewControllerDataSource, UIPageViewControllerDelegate {
    func pageViewController(_ pageViewController: UIPageViewController,
                            viewControllerBefore viewController: UIViewController) -> UIViewController? {
        page(nextTo: viewController, offset: -1)
    }

    func pageViewController(_ pageViewController: UIPageViewController,
                            viewControllerAfter viewController: UIViewController) -> UIViewController? {
        page(nextTo: viewController, offset: 1)
    }

    /// 用手滑完一頁，上面的標題跟著換
    func pageViewController(_ pageViewController: UIPageViewController, didFinishAnimating finished: Bool,
                            previousViewControllers: [UIViewController], transitionCompleted completed: Bool) {
        guard completed, let shown = pageViewController.viewControllers?.first,
              let index = pages.firstIndex(of: shown) else { return }
        currentIndex = index
        titleView.select(index, animated: true)
    }

    private func page(nextTo viewController: UIViewController, offset: Int) -> UIViewController? {
        guard let index = pages.firstIndex(of: viewController), pages.indices.contains(index + offset) else { return nil }
        return pages[index + offset]
    }
}
