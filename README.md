# ZB_Training

直播練習。

| 資料夾 | 內容 |
| --- | --- |
| `ZBLive/` | 新版：UIKit＋Storyboard，iOS 17 以上，可看播、可開播 |
| `Live_Training/` | 2018 年的舊版，留著對照。少了 Podfile 和幾個檔案，沒辦法 build |
| `Resource/` | 舊版的圖片素材，新版沒有用到 |

## 新版怎麼跑

用 Xcode 26 以上打開 `ZBLive/ZBLive.xcodeproj`，選 iPhone 按 ⌘R；測試按 ⌘U。

第一次打開時，Xcode 會自動下載推流套件 [HaishinKit](https://github.com/HaishinKit/HaishinKit.swift)（BSD-3-Clause），要等一下。看播可以用模擬器，**開播要用實機**（模擬器沒有相機）。

## 功能

- **首頁**：推薦／遊戲／娛樂／趣玩分頁、自動輪播、分類、「更多」、搜尋
- **直播**：所有直播間，照人數排，下拉重新整理
- **追蹤**：在直播間按過「追蹤」的主播
- **開播**：「直播」分頁右上角。相機預覽、切換鏡頭、靜音、直播時間，直向 720p
- **我的**：開播設定、看我的直播、觀看紀錄、彈幕開關
- **直播間**：HLS 播放、彈幕、聊天室、橫向全螢幕、斷線重試

## 目前是示範資料

- 直播間清單在 `ZBLive/ZBLive/Resources/sample-live.json`，影片是 Apple 公開的 HLS 測試影片，不是真的直播。
- 聊天室訊息由 App 自動產生（`ChatFeed.swift`），自己送的訊息只有自己看得到。
- 接自己的後端：寫一個實作 `LiveService` 的型別，換掉 `LiveService.swift` 裡的 `AppServices.live`。
- 開播是真的會推流，但自己的直播還不會出現在直播間清單裡（要有後端），用「我的 › 看我的直播」看。

## 怎麼測試開播

App 用標準的 RTMP／RTMPS 推流，支援「推流網址＋串流金鑰」的平台都能填。先用自己的 Mac 測最簡單：

1. 在 Mac 裝免費的直播伺服器 [MediaMTX](https://github.com/bluenviron/mediamtx) 並執行：

   ```bash
   brew install mediamtx
   MTX_HLSVARIANT=mpegts mediamtx
   ```

   要設 `mpegts`，因為預設的低延遲 HLS 在 iPhone 上需要 HTTPS。
2. 手機和 Mac 連同一個 Wi-Fi。Mac 的名稱在「系統設定 › 一般 › 共享」最下面，例如 `my-mac.local`。
3. App 裡「我的 › 開播設定」填：

   | 欄位 | 填什麼 |
   | --- | --- |
   | 推流網址 | `rtmp://my-mac.local/live` |
   | 串流金鑰 | `me`（自己取） |
   | 觀看網址 | `http://my-mac.local:8888/live/me/index.m3u8` |

4. 「直播」分頁右上角 → 開始直播。
5. 在 Mac 的 Safari 打開觀看網址，或在另一台裝置（模擬器也行）填一樣的觀看網址，按「我的 › 看我的直播」。畫面會慢幾秒，這是 HLS 正常的延遲。

這樣架的伺服器沒有密碼，只適合在家裡的 Wi-Fi 測試。

App 進背景時直播會結束，因為 iOS 不讓背景 App 用相機。HaishinKit 的文件提到，從 Xcode 直接執行時開相機偶爾會卡住；遇到的話，把 App 關掉，從手機主畫面重開。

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
