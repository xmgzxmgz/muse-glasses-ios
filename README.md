# Muse 眼鏡（iPhone 版 v0.1.1）

給小米 AI 眼鏡用的 iPhone 伴隨程式。iOS 不讓第三方 App 使用眼鏡的
Bluetooth Classic SPP 協議（非 MFi 裝置被擋），所以 v0.1 走 iOS 允許的兩條路：

1. **眼鏡當藍牙耳麥**：檢查眼鏡是否在音訊路徑上，用眼鏡麥克風錄語音筆記、
   用眼鏡喇叭播放，再分享到 Muse App。
2. **BLE 協議探測**：掃描眼鏡有沒有公開 GATT 服務。如果有，下一版就能在
   iOS 上直接做觸控事件、拍照指令等控制；如果沒有，控制層只能靠
   Android / Mac 橋接。

## 在你的 Mac 上編譯安裝

需要 Xcode（App Store 免費下載，檔案很大，先裝好）。

```bash
brew install xcodegen   # 沒裝 Homebrew 的話先裝，或用下面的手動方式
cd muse-glasses-ios
xcodegen generate
open MuseGlasses.xcodeproj
```

在 Xcode 裡：

1. 選 MuseGlasses target → Signing & Capabilities → Team 選你的 Apple ID
   （免費帳號也可以，簽名 7 天過期，過期重跑一次就好）。
2. iPhone 用傳輸線接 Mac，左上角裝置選你的 iPhone。
3. 按 ▶ Run。第一次要在 iPhone「設定 → 一般 → VPN 與裝置管理」信任開發者。

不想裝 XcodeGen 的話：Xcode 新建 iOS App 專案（SwiftUI），把 `MuseGlasses/`
裡的 4 個 Swift 檔拖進去，Info.plist 換成這裡的，再到 Signing 選 Team 即可。

## 使用

1. 先在 iPhone 藍牙設定裡把小米 AI 眼鏡配對好，戴上眼鏡。
2. 開 App，看「眼鏡音訊」是否顯示眼鏡已在音訊路徑上。
3. 按「開始錄音」對眼鏡說話 → 停止 → 播放確認 → 分享到 Muse。
4. 按「掃描附近 BLE 裝置」，找到眼鏡（名稱可能含 Xiaomi / Glasses），
   點它看 GATT 服務清單，把 log 截圖或複製回來，決定下一版怎麼做。

## 想直接跟 Muse 即時語音通話（不用等下一版）

社群已經有開源的 iOS Muse Gadget 客戶端 Pal Again
（https://github.com/exrector/muse-gadget-ios ，Apache-2.0，
App Store / TestFlight 有現成版）。它把 iPhone 變成 Muse 裝置，
支援即時語音通話和「Hey Muse」喚醒。配對時需要另一台裝了 Muse 的
裝置掃它（手機不能發現自己），你可以用 iPad 或舊 iPhone 配對，
之後日常使用走 Wi-Fi，眼鏡當它的藍牙耳麥即可。

## 下一版路線

- 若 BLE 探測找到可寫的 GATT 特徵：移植 A5A5 協議幀到 BLE 通道，
  做觸控鏡腿喚醒、拍照問 Muse。
- 若沒有：把 Pal Again 的 Muse Gadget 核心（Noise 會話）併進來，
  本 App 直接變成 Muse 即時通話端，眼鏡只負責收音和播報。

## v0.1.1 修正

- 修好第一次按 BLE 掃描沒反應的問題（CoreBluetooth 狀態未就緒就先掃描）。
- BLE log 區新增「複製 log 給 Muse」按鈕，掃完直接複製貼回對話即可。
- 補齊 Info.plist 標準欄位，避免 XcodeGen 產生的專案缺 bundle 識別欄位。
