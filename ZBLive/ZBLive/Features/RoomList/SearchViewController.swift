import UIKit

/// 搜尋直播間：標題、主播、分類
final class SearchViewController: RoomListViewController, UISearchResultsUpdating {
    private let searchController = UISearchController(searchResultsController: nil)

    override func viewDidLoad() {
        source = .query(.search(""))
        super.viewDidLoad()

        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = "標題、主播或分類"
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true
    }

    func updateSearchResults(for searchController: UISearchController) {
        let text = searchController.searchBar.text ?? ""
        // 點進搜尋框也會呼叫這裡，文字沒變就不用重找
        if case .query(.search(let current)) = source, current == text { return }
        source = .query(.search(text))
        reload()
    }

    override func emptyConfiguration() -> UIContentUnavailableConfiguration {
        guard case .query(.search(let text)) = source, !text.isEmpty else {
            var configuration = UIContentUnavailableConfiguration.empty()
            configuration.image = UIImage(systemName: "magnifyingglass")
            configuration.text = "想看什麼？"
            return configuration
        }
        return .search()
    }
}
