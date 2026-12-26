import Foundation

/// 直播資料從哪裡來。
/// 📘 畫面只認得這個 protocol，不知道後面是示範資料還是真的 API。
///    接自己的後端時，寫一個新的型別實作這兩個函式，再改 `AppServices.live` 就好，畫面不用動。
protocol LiveService: Sendable {
    func homeFeed() async throws -> HomeFeed
    func rooms(_ query: RoomQuery) async throws -> [Room]
}

enum AppServices {
    static let live: any LiveService = SampleLiveService()
}

/// 讀 App 裡附的 sample-live.json
struct SampleLiveService: LiveService {
    enum Failure: LocalizedError {
        case missingFile

        var errorDescription: String? { "找不到示範資料" }
    }

    struct Catalog: Codable, Sendable {
        let bannerIDs: [String]
        let categories: [LiveCategory]
        let rooms: [Room]
    }

    private let loadData: @Sendable () throws -> Data
    private let delay: Duration

    init() {
        self.init(delay: .milliseconds(300)) {
            guard let url = Bundle.main.url(forResource: "sample-live", withExtension: "json") else {
                throw Failure.missingFile
            }
            return try Data(contentsOf: url)
        }
    }

    /// 測試用：自己給資料，也不用等
    init(delay: Duration, loadData: @escaping @Sendable () throws -> Data) {
        self.delay = delay
        self.loadData = loadData
    }

    // 📘 舊版：DispatchGroup 的 enter／leave 等三個請求都回來才更新畫面，
    //    其中一個失敗沒呼叫 leave 就永遠等不到。
    //    async/await 失敗會直接 throw，不會卡住。
    func homeFeed() async throws -> HomeFeed {
        let catalog = try await catalog()
        let sections = catalog.categories.compactMap { category -> HomeFeed.Section? in
            let rooms = catalog.rooms
                .filter { $0.categoryID == category.id }
                .sorted { $0.viewers > $1.viewers }
            return rooms.isEmpty ? nil : .init(category: category, rooms: Array(rooms.prefix(4)))
        }
        return HomeFeed(banners: Self.pick(catalog.bannerIDs, from: catalog.rooms), sections: sections)
    }

    func rooms(_ query: RoomQuery) async throws -> [Room] {
        let catalog = try await catalog()
        let byViewers = catalog.rooms.sorted { $0.viewers > $1.viewers }

        switch query {
        case .all:
            return byViewers
        case .channel(let channel):
            let ids = Set(catalog.categories.filter { $0.channel == channel }.map(\.id))
            return byViewers.filter { ids.contains($0.categoryID) }
        case .category(let id):
            return byViewers.filter { $0.categoryID == id }
        case .search(let text):
            let keyword = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !keyword.isEmpty else { return [] }
            let categoryNames = Dictionary(uniqueKeysWithValues: catalog.categories.map { ($0.id, $0.name) })
            return byViewers.filter { room in
                [room.title, room.streamer, categoryNames[room.categoryID] ?? ""]
                    .contains { $0.range(of: keyword, options: .caseInsensitive) != nil }
            }
        case .ids(let ids):
            return Self.pick(ids, from: catalog.rooms)
        }
    }

    private func catalog() async throws -> Catalog {
        // 假裝在等網路，才看得到「載入中」
        try await Task.sleep(for: delay)
        return try JSONDecoder().decode(Catalog.self, from: loadData())
    }

    private static func pick(_ ids: [String], from rooms: [Room]) -> [Room] {
        ids.compactMap { id in rooms.first { $0.id == id } }
    }
}
