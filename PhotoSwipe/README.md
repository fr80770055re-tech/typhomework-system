# PhotoSwipe：iPhone 照片快速篩選

一張一張滑過相簿：**左滑保留、右滑刪除**。標記要刪的照片會先放進「待刪除」清單，最後按一次就批次刪除。iOS 只會跳一次系統確認，刪掉的照片會進「最近刪除」，30 天內都能救回來。

## 功能

- 讀取整個相簿（只讀照片，不含影片），可以選擇從最新或從最舊開始
- 左滑保留、右滑刪除，也可以按下方按鈕；可以復原上一步
- 會記住進度：已保留的照片下次打開不會再出現
- 刪除前可以檢查：在待刪除清單點一下照片就改回保留
- 存在 iCloud 的照片也能載入

## 在 Mac 上建立專案（約 5 分鐘）

需要 Xcode 15 以上，iPhone 要 iOS 17 以上。

1. 打開 Xcode → **File → New → Project… → iOS → App**
   - Product Name：`PhotoSwipe`
   - Interface：**SwiftUI**，Language：**Swift**
   - Storage 選 None，不要勾選 Tests
2. 在左側檔案列表刪除 Xcode 自動產生的 `ContentView.swift` 和 `PhotoSwipeApp.swift`（選 Move to Trash）。
3. 把這個資料夾裡 `PhotoSwipe/` 的 5 個 `.swift` 檔拖進 Xcode 左側的 PhotoSwipe 群組，勾選 **Copy items if needed** 和你的 target。
4. 加相簿權限說明：點專案 → 選 target **PhotoSwipe** → **Info** 分頁 → 在 Custom iOS Target Properties 按 `+`，新增
   - Key：`Privacy - Photo Library Usage Description`
   - Value：`用來瀏覽並刪除你選擇的照片`

   沒有這一項的話，App 一請求權限就會閃退。
5. 確認部署版本：target → **General** → Minimum Deployments 設成 **iOS 17.0** 以上。

## 安裝到 iPhone

1. iPhone 用線接 Mac，或在同一個 Wi‑Fi 下配對過。
2. Xcode → target → **Signing & Capabilities** → 勾 Automatically manage signing，Team 選你的 Apple ID（沒有的話按 Add Account 登入）。
3. 上方裝置選你的 iPhone，按 ▶︎ 執行。
4. 第一次要在 iPhone 上：**設定 → 一般 → VPN 與裝置管理** → 信任你的開發者憑證；iOS 16 以上還要到 **設定 → 隱私權與安全性 → 開發者模式** 打開它。

> 免費 Apple ID 簽的 App 每 7 天會失效，到時候接上 Mac 再按一次 ▶︎ 就好，資料不會不見。付費開發者帳號（US$99/年）則是一年有效。

## 權限選「限制存取」的話

如果允許權限時選了「僅限選取的照片」，App 只會看到你選的那些。想看全部，到 **設定 → PhotoSwipe → 照片** 改成「完整存取」。
