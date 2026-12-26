import UIKit

/// 首頁「推薦」：輪播 → 分類 → 一組一組的直播間
final class RecommendViewController: UICollectionViewController {
    private enum Section: Hashable {
        case banners
        case categories
        case rooms(LiveCategory)
    }

    // 同一間直播可能同時在輪播和分組裡，所以用不同的 case 分開，每個項目才不會重複
    private enum Item: Hashable {
        case banner(Room)
        case category(LiveCategory)
        case room(Room)
    }

    private var dataSource: UICollectionViewDiffableDataSource<Section, Item>?
    private var loadTask: Task<Void, Never>?
    private var autoScrollTask: Task<Void, Never>?
    private var bannerPage = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        setUpCollectionView()
        reload()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        startAutoScroll()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        autoScrollTask?.cancel()
    }

    override func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        switch dataSource?.itemIdentifier(for: indexPath) {
        case .banner(let room), .room(let room): openRoom(room)
        case .category(let category): showAll(category)
        case nil: break
        }
    }

    private func showAll(_ category: LiveCategory) {
        let list = RoomListViewController.make(source: .query(.category(category.id)), title: category.name)
        if let list { navigationController?.pushViewController(list, animated: true) }
    }

    // MARK: - 資料

    private func reload() {
        if dataSource?.snapshot().numberOfItems == 0 {
            contentUnavailableConfiguration = UIContentUnavailableConfiguration.loading()
        }
        loadTask?.cancel()
        loadTask = Task { [weak self] in
            let result: Result<HomeFeed, any Error>
            do {
                result = .success(try await AppServices.live.homeFeed())
            } catch {
                result = .failure(error)
            }
            guard !Task.isCancelled else { return }
            self?.finish(result)
        }
    }

    private func finish(_ result: Result<HomeFeed, any Error>) {
        collectionView.refreshControl?.endRefreshing()
        switch result {
        case .success(let feed):
            contentUnavailableConfiguration = nil
            var snapshot = NSDiffableDataSourceSnapshot<Section, Item>()
            snapshot.appendSections([.banners, .categories])
            snapshot.appendItems(feed.banners.map(Item.banner), toSection: .banners)
            snapshot.appendItems(feed.sections.map { Item.category($0.category) }, toSection: .categories)
            for group in feed.sections {
                snapshot.appendSections([.rooms(group.category)])
                snapshot.appendItems(group.rooms.map(Item.room), toSection: .rooms(group.category))
            }
            dataSource?.apply(snapshot, animatingDifferences: false)
        case .failure(let error):
            guard dataSource?.snapshot().numberOfItems == 0 else { return }
            contentUnavailableConfiguration = UIContentUnavailableConfiguration.loadFailed(error) { [weak self] in
                self?.reload()
            }
        }
    }

    // MARK: - 輪播

    // 📘 舊版用 Timer，要自己記得 invalidate、加進 RunLoop；
    //    用 Task 迴圈，離開畫面時 cancel 就停了。
    private func startAutoScroll() {
        autoScrollTask?.cancel()
        // 使用者開了「減少動態效果」就不要自己動
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        autoScrollTask = Task { [weak self] in
            var lastPage = self?.bannerPage ?? 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(4))
                guard !Task.isCancelled, let self else { return }
                // 這 4 秒內使用者自己滑過，就這次先不動
                if bannerPage == lastPage { showNextBanner() }
                lastPage = bannerPage
            }
        }
    }

    private func showNextBanner() {
        let count = dataSource?.snapshot().numberOfItems(ifPresentIn: .banners) ?? 0
        // 往下滑、看不到完整輪播時不動，不然整頁會被拉回上面
        let isAtTop = collectionView.contentOffset.y + collectionView.adjustedContentInset.top < 20
        guard count > 1, isAtTop, !collectionView.isDragging else { return }
        bannerPage = (bannerPage + 1) % count
        collectionView.scrollToItem(at: IndexPath(item: bannerPage, section: 0), at: .centeredHorizontally, animated: true)
    }

    // MARK: - 排版

    private func setUpCollectionView() {
        collectionView.register(RoomCell.nib, forCellWithReuseIdentifier: RoomCell.reuseID)
        for id in [BannerCell.reuseID, CategoryCell.reuseID] {
            collectionView.register(UINib(nibName: id, bundle: nil), forCellWithReuseIdentifier: id)
        }
        collectionView.register(
            UINib(nibName: SectionHeaderView.reuseID, bundle: nil),
            forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
            withReuseIdentifier: SectionHeaderView.reuseID)

        let refresh = UIRefreshControl()
        refresh.addAction(UIAction { [weak self] _ in self?.reload() }, for: .valueChanged)
        collectionView.refreshControl = refresh

        let source = UICollectionViewDiffableDataSource<Section, Item>(collectionView: collectionView) {
            collectionView, indexPath, item in
            switch item {
            case .banner(let room):
                let cell = collectionView.dequeueReusableCell(withReuseIdentifier: BannerCell.reuseID, for: indexPath)
                (cell as? BannerCell)?.show(room)
                return cell
            case .category(let category):
                let cell = collectionView.dequeueReusableCell(withReuseIdentifier: CategoryCell.reuseID, for: indexPath)
                (cell as? CategoryCell)?.show(category)
                return cell
            case .room(let room):
                let cell = collectionView.dequeueReusableCell(withReuseIdentifier: RoomCell.reuseID, for: indexPath)
                (cell as? RoomCell)?.show(room)
                return cell
            }
        }
        source.supplementaryViewProvider = { [weak self] collectionView, kind, indexPath in
            let view = collectionView.dequeueReusableSupplementaryView(
                ofKind: kind, withReuseIdentifier: SectionHeaderView.reuseID, for: indexPath)
            if case .rooms(let category) = self?.dataSource?.sectionIdentifier(for: indexPath.section) {
                (view as? SectionHeaderView)?.show(category) { self?.showAll(category) }
            }
            return view
        }
        dataSource = source

        collectionView.collectionViewLayout = UICollectionViewCompositionalLayout { [weak self] index, _ in
            switch self?.dataSource?.sectionIdentifier(for: index) {
            case .banners: self?.bannerSection()
            case .categories: Self.categorySection()
            case .rooms, nil: Self.roomSection()
            }
        }
    }

    private func bannerSection() -> NSCollectionLayoutSection {
        let item = NSCollectionLayoutItem(layoutSize: .init(
            widthDimension: .fractionalWidth(1), heightDimension: .fractionalHeight(1)))
        item.contentInsets = .init(top: 0, leading: 16, bottom: 0, trailing: 16)
        let group = NSCollectionLayoutGroup.horizontal(
            layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .fractionalWidth(0.48)),
            subitems: [item])
        let section = NSCollectionLayoutSection(group: group)
        // 📘 整頁直向捲動，只有這一組可以橫向一頁一頁滑。
        //    舊版要在 collectionView 上面再疊一個 RecommendCycleView 才做得到。
        section.orthogonalScrollingBehavior = .groupPagingCentered
        section.contentInsets = .init(top: 12, leading: 0, bottom: 8, trailing: 0)
        section.visibleItemsInvalidationHandler = { [weak self] _, offset, environment in
            let width = environment.container.contentSize.width
            guard width > 0 else { return }
            self?.bannerPage = max(0, Int((offset.x / width).rounded()))
        }
        return section
    }

    private static func categorySection() -> NSCollectionLayoutSection {
        let item = NSCollectionLayoutItem(layoutSize: .init(
            widthDimension: .fractionalWidth(1), heightDimension: .estimated(84)))
        let group = NSCollectionLayoutGroup.horizontal(
            layoutSize: .init(widthDimension: .absolute(76), heightDimension: .estimated(84)),
            subitems: [item])
        let section = NSCollectionLayoutSection(group: group)
        section.orthogonalScrollingBehavior = .continuous
        section.contentInsets = .init(top: 8, leading: 8, bottom: 12, trailing: 8)
        return section
    }

    private static func roomSection() -> NSCollectionLayoutSection {
        let section = NSCollectionLayoutSection.roomGrid()
        section.boundarySupplementaryItems = [
            NSCollectionLayoutBoundarySupplementaryItem(
                layoutSize: .init(widthDimension: .fractionalWidth(1), heightDimension: .estimated(44)),
                elementKind: UICollectionView.elementKindSectionHeader,
                alignment: .top),
        ]
        return section
    }
}

private extension NSDiffableDataSourceSnapshot {
    /// 還沒有這一組時回傳 0（直接問不存在的 section 會閃退）
    func numberOfItems(ifPresentIn section: SectionIdentifierType) -> Int {
        indexOfSection(section) == nil ? 0 : numberOfItems(inSection: section)
    }
}
