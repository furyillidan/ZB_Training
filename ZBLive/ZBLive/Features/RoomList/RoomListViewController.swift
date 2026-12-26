import UIKit

/// 兩欄的直播間列表。「直播」「追蹤」分頁、首頁的分類頁、觀看紀錄都用這一個。
class RoomListViewController: UICollectionViewController {
    enum Source {
        case query(RoomQuery)
        case following
        case history
    }

    /// 📘 @IBInspectable：可以直接在 storyboard 的屬性面板填。
    ///    Follow.storyboard 填 "following"，其他沒填的就是全部直播。
    @IBInspectable var sourceName: String = "" {
        didSet {
            if sourceName == "following" { source = .following }
        }
    }

    var source: Source = .query(.all)

    // 📘 Diffable Data Source：給它一份新的資料快照，它自己算出要插入、刪除哪幾格。
    //    ≈ 舊版的 numberOfItemsInSection + cellForItemAt + reloadData。
    private lazy var rooms = UICollectionViewDiffableDataSource<Int, Room>(collectionView: collectionView) {
        collectionView, indexPath, room in
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: RoomCell.reuseID, for: indexPath)
        (cell as? RoomCell)?.show(room)
        return cell
    }
    private var loadTask: Task<Void, Never>?

    /// 從程式建立（畫面在 RoomList.storyboard）
    static func make(source: Source, title: String) -> RoomListViewController? {
        let storyboard = UIStoryboard(name: "RoomList", bundle: nil)
        let viewController = storyboard.instantiateInitialViewController() as? RoomListViewController
        viewController?.source = source
        viewController?.title = title
        return viewController
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        collectionView.register(RoomCell.nib, forCellWithReuseIdentifier: RoomCell.reuseID)
        collectionView.collectionViewLayout = UICollectionViewCompositionalLayout { _, _ in .roomGrid() }
        collectionView.dataSource = rooms

        let refresh = UIRefreshControl()
        refresh.addAction(UIAction { [weak self] _ in self?.reload() }, for: .valueChanged)
        collectionView.refreshControl = refresh

        if case .query = source { reload() }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // 追蹤、觀看紀錄可能在直播間裡被改過，每次回來都重讀
        switch source {
        case .following, .history: reload()
        case .query: break
        }
    }

    override func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        if let room = rooms.itemIdentifier(for: indexPath) { openRoom(room) }
    }

    func reload() {
        let query: RoomQuery = switch source {
        case .query(let query): query
        case .following: .ids(UserLibrary.shared.followedIDs)
        case .history: .ids(UserLibrary.shared.historyIDs)
        }

        if rooms.snapshot().numberOfItems == 0 {
            contentUnavailableConfiguration = UIContentUnavailableConfiguration.loading()
        }
        loadTask?.cancel() // 連續搜尋時，只留最後一次的結果
        loadTask = Task { [weak self] in
            let result: Result<[Room], any Error>
            do {
                result = .success(try await AppServices.live.rooms(query))
            } catch {
                result = .failure(error)
            }
            guard !Task.isCancelled else { return }
            self?.finish(result)
        }
    }

    private func finish(_ result: Result<[Room], any Error>) {
        collectionView.refreshControl?.endRefreshing()
        switch result {
        case .success(let list):
            var snapshot = NSDiffableDataSourceSnapshot<Int, Room>()
            snapshot.appendSections([0])
            snapshot.appendItems(list)
            rooms.apply(snapshot, animatingDifferences: view.window != nil)
            contentUnavailableConfiguration = list.isEmpty ? emptyConfiguration() : nil
        case .failure(let error):
            // 已經有內容就留著，不要整頁換成錯誤
            guard rooms.snapshot().numberOfItems == 0 else { return }
            contentUnavailableConfiguration = UIContentUnavailableConfiguration.loadFailed(error) { [weak self] in
                self?.reload()
            }
        }
    }

    /// 沒有東西時顯示什麼
    func emptyConfiguration() -> UIContentUnavailableConfiguration {
        var configuration = UIContentUnavailableConfiguration.empty()
        switch source {
        case .following:
            configuration.image = UIImage(systemName: "heart")
            configuration.text = "還沒有追蹤的主播"
            configuration.secondaryText = "在直播間按「追蹤」，就會出現在這裡"
        case .history:
            configuration.image = UIImage(systemName: "clock")
            configuration.text = "還沒有觀看紀錄"
        case .query:
            configuration.image = UIImage(systemName: "tv")
            configuration.text = "目前沒有直播"
        }
        return configuration
    }
}

extension UIContentUnavailableConfiguration {
    /// 讀取失敗＋「重試」按鈕
    static func loadFailed(_ error: any Error, retry: @escaping () -> Void) -> UIContentUnavailableConfiguration {
        var configuration = UIContentUnavailableConfiguration.empty()
        configuration.image = UIImage(systemName: "wifi.exclamationmark")
        configuration.text = "讀取失敗"
        configuration.secondaryText = error.localizedDescription
        configuration.button = .bordered()
        configuration.button.title = "重試"
        configuration.buttonProperties.primaryAction = UIAction { _ in retry() }
        return configuration
    }
}
