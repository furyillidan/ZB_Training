# ZB_Training

直播練習。

| 資料夾 | 內容 |
| --- | --- |
| `ZBLive/` | 新版：UIKit＋Storyboard，iOS 17 以上，不用 CocoaPods |
| `Live_Training/` | 2018 年的舊版，留著對照。少了 Podfile 和幾個檔案，沒辦法 build |
| `Resource/` | 舊版的圖片素材，新版沒有用到 |

## 新版怎麼跑

用 Xcode 16 以上打開 `ZBLive/ZBLive.xcodeproj`，選 iPhone 模擬器按 ⌘R；測試按 ⌘U。

## 功能

- **首頁**：推薦／遊戲／娛樂／趣玩分頁、自動輪播、分類、「更多」、搜尋
- **直播**：所有直播間，照人數排，下拉重新整理
- **追蹤**：在直播間按過「追蹤」的主播
- **我的**：觀看紀錄、彈幕開關
- **直播間**：HLS 播放、彈幕、聊天室、橫向全螢幕、斷線重試

## 目前是示範資料

- 直播間清單在 `ZBLive/ZBLive/Resources/sample-live.json`，影片是 Apple 公開的 HLS 測試影片，不是真的直播。
- 聊天室訊息由 App 自動產生（`ChatFeed.swift`），自己送的訊息只有自己看得到。
- 接自己的後端：寫一個實作 `LiveService` 的型別，換掉 `LiveService.swift` 裡的 `AppServices.live`。
- 只有「看」直播；「開播」（手機推流）需要推流伺服器，還沒做。

## 新舊對照

| 舊版（2018） | 新版 |
| --- | --- |
| Alamofire＋KVC 字典轉 model | `async/await`＋`Codable` |
| `DispatchGroup` 等多個請求 | `async throws` |
| `UICollectionViewFlowLayout`、`kScreenW` 自己算寬度 | Compositional Layout |
| `cellForItemAt`＋`reloadData` | Diffable Data Source |
| `PageContentView`（自己用 collectionView 做） | `UIPageViewController`＋Container View |
| 輪播用 `Timer` | `Task` 迴圈 |
| 程式裡加四個分頁 | `Main.storyboard` 的 Storyboard Reference |

程式裡 `📘` 開頭的註解是教學說明。在 `ZBLive/ZBLive/` 底下新增檔案，Xcode 會自動加進專案。
