import XCTest
@testable import ZBLive

final class ZBLiveTests: XCTestCase {
    private let service = SampleLiveService(delay: .zero) {
        let json = """
        {"bannerIDs":["b","a","missing"],
         "categories":[
           {"id":"moba","name":"手遊","symbol":"gamecontroller","channel":"game"},
           {"id":"music","name":"音樂","symbol":"music.note","channel":"entertainment"},
           {"id":"empty","name":"空的","symbol":"circle","channel":"fun"}],
         "rooms":[
           {"id":"a","title":"深夜排位","streamer":"Leo","categoryID":"moba","viewers":10,"city":"台南","symbol":"x","streamURL":"https://example.com/a.m3u8"},
           {"id":"b","title":"木吉他","streamer":"小雨","categoryID":"music","viewers":30,"city":"台北","symbol":"x","streamURL":"https://example.com/b.m3u8"},
           {"id":"c","title":"新手教學","streamer":"阿宏","categoryID":"moba","viewers":20,"city":"高雄","symbol":"x","streamURL":"https://example.com/c.m3u8"}]}
        """
        return Data(json.utf8)
    }

    func testViewerCount() {
        XCTAssertEqual(ViewerCount.text(-5), "0")
        XCTAssertEqual(ViewerCount.text(9_999), "9999")
        XCTAssertEqual(ViewerCount.text(10_000), "1萬")
        XCTAssertEqual(ViewerCount.text(12_999), "1.2萬")
        XCTAssertEqual(ViewerCount.text(1_050_000), "105萬")
    }

    func testHomeFeedSkipsEmptyCategoriesAndMissingBanners() async throws {
        let feed = try await service.homeFeed()
        XCTAssertEqual(feed.banners.map(\.id), ["b", "a"])
        XCTAssertEqual(feed.sections.map(\.category.id), ["moba", "music"])
        XCTAssertEqual(feed.sections[0].rooms.map(\.id), ["c", "a"])
    }

    func testRoomQueries() async throws {
        func ids(_ query: RoomQuery) async throws -> [String] {
            try await service.rooms(query).map(\.id)
        }
        let all = try await ids(.all)
        XCTAssertEqual(all, ["b", "c", "a"])
        let game = try await ids(.channel(.game))
        XCTAssertEqual(game, ["c", "a"])
        let music = try await ids(.category("music"))
        XCTAssertEqual(music, ["b"])
        let picked = try await ids(.ids(["a", "gone", "b"]))
        XCTAssertEqual(picked, ["a", "b"])
        let byName = try await ids(.search(" leo "))
        XCTAssertEqual(byName, ["a"])
        let byCategory = try await ids(.search("手遊"))
        XCTAssertEqual(byCategory, ["c", "a"])
        let blank = try await ids(.search("  "))
        XCTAssertEqual(blank, [])
    }

    @MainActor
    func testLibraryKeepsOrderAndLimit() throws {
        let name = "ZBLiveTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let library = UserLibrary(defaults: defaults)

        library.toggleFollow("a")
        library.toggleFollow("b")
        XCTAssertEqual(library.followedIDs, ["b", "a"])
        library.toggleFollow("b")
        XCTAssertFalse(library.isFollowing("b"))

        for index in 0..<60 { library.recordVisit("\(index)") }
        library.recordVisit("30")
        XCTAssertEqual(library.historyIDs.count, UserLibrary.historyLimit)
        XCTAssertEqual(Array(library.historyIDs.prefix(2)), ["30", "59"])
        library.clearHistory()
        XCTAssertEqual(library.historyIDs, [])

        XCTAssertTrue(library.isDanmakuVisible)
        library.isDanmakuVisible = false
        XCTAssertFalse(UserLibrary(defaults: defaults).isDanmakuVisible)
    }

    func testBroadcastSettings() {
        let good = BroadcastSettings(ingestURL: " rtmp://mac.local/live\n", streamKey: " me ", playbackURL: "http://mac.local:8888/live/me/index.m3u8").trimmed
        XCTAssertNil(good.problem)
        XCTAssertEqual(good.streamKey, "me")
        XCTAssertEqual(good.playback?.port, 8888)

        func problem(_ change: (inout BroadcastSettings) -> Void) -> BroadcastSettings.Problem? {
            var copy = good
            change(&copy)
            return copy.problem
        }
        for bad in ["", "https://mac.local/live", "rtmp://mac.local", "rtmp://mac.local/", "rtmp:///live"] {
            XCTAssertEqual(problem { $0.ingestURL = bad }, .ingestURL, bad)
        }
        XCTAssertNil(problem { $0.ingestURL = "rtmps://live.example.com:443/app" })
        XCTAssertEqual(problem { $0.streamKey = "" }, .streamKey)
        XCTAssertEqual(problem { $0.playbackURL = "rtmp://mac.local/live/me" }, .playbackURL)
        XCTAssertNil(problem { $0.playbackURL = "" })
    }

    func testLiveDuration() {
        XCTAssertEqual(LiveDuration.text(-3), "00:00")
        XCTAssertEqual(LiveDuration.text(65), "01:05")
        XCTAssertEqual(LiveDuration.text(3_725), "1:02:05")
    }

    func testMyMessage() {
        XCTAssertNil(ChatMessage.mine(" \n "))
        XCTAssertEqual(ChatMessage.mine(" 嗨 ")?.text, "嗨")
        XCTAssertEqual(ChatMessage.mine(String(repeating: "啊", count: 80))?.text.count, ChatMessage.maxLength)
    }

    func testDanmakuTracksDoNotOverlap() {
        var tracks = DanmakuTracks()
        XCTAssertEqual(tracks.claim(textWidth: 66, trackCount: 2, now: 100), 0) // 66+24=90 點 → 1 秒後空出來
        XCTAssertEqual(tracks.claim(textWidth: 66, trackCount: 2, now: 100), 1)
        XCTAssertNil(tracks.claim(textWidth: 66, trackCount: 2, now: 100.5))
        XCTAssertEqual(tracks.claim(textWidth: 66, trackCount: 2, now: 101), 0)
        XCTAssertNil(tracks.claim(textWidth: 66, trackCount: 0, now: 200))
        XCTAssertEqual(DanmakuTracks.duration(textWidth: 90, screenWidth: 360), 5)
    }

    /// 附在 App 裡的示範資料要讀得出來，而且 id 都對得上
    func testBundledSample() async throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "sample-live", withExtension: "json"))
        let catalog = try JSONDecoder().decode(SampleLiveService.Catalog.self, from: Data(contentsOf: url))
        let roomIDs = Set(catalog.rooms.map(\.id))
        XCTAssertEqual(roomIDs.count, catalog.rooms.count)
        XCTAssertTrue(roomIDs.isSuperset(of: catalog.bannerIDs))
        let categoryIDs = Set(catalog.categories.map(\.id))
        XCTAssertTrue(catalog.rooms.allSatisfy { categoryIDs.contains($0.categoryID) })
        XCTAssertEqual(Set(catalog.categories.map(\.channel)), Set(Channel.allCases))
    }
}
