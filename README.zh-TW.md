<p align="center">
  <img src="docs/images/keytandem-icon.png" width="96" height="96" alt="">
</p>

<h1 align="center">KeyTandem</h1>

<p align="center"><strong>切換 App，輸入法跟著換。</strong></p>

<p align="center">
  <a href="https://github.com/LONAHOM23/KeyTandem/releases/latest"><strong>下載 Mac 版</strong></a><br>
  免費開源 · macOS 13 以上 · Apple Silicon 與 Intel
</p>

<p align="center">
  <a href="README.md">English</a> · 繁體中文 · <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <img src="docs/images/app-rules.png" width="860" alt="KeyTandem 的 App 規則視窗，顯示六個 App 的輸入法和開啟快捷鍵。"><br>
  <sub>示範規則：Ableton Live → ABC · 微信 → 鼠鬚管</sub>
</p>

KeyTandem 是一款讓 Mac 自動切換輸入法的原生選單列工具，也能用全域快捷鍵開啟常用 App 和資料夾。想在 Mac 不同 App 使用不同輸入法？例如在微信用中文、回到編輯器用 ABC，只要各自設定一條規則，切換 App 時就會套用對應的輸入法。

## 安裝

需要 macOS 13 以上，支援 Intel 和 Apple Silicon。從 [GitHub Releases](https://github.com/LONAHOM23/KeyTandem/releases) 下載 `KeyTandem-1.0.0.zip`，解壓縮後將 `KeyTandem.app` 拖到「應用程式」並開啟，再從選單列選擇「管理規則⋯」。

發布成品使用臨時簽名，未經 Developer ID 簽名及 Apple 公證。若 macOS 顯示安全提示，請先確認檔案來源，再參考 [Apple 的開啟 App 說明](https://support.apple.com/zh-tw/102445)。

## 使用提醒：關閉 macOS 的文件輸入法記憶

使用 KeyTandem 的 App 規則時，建議關閉 macOS 的「自動切換至文件的輸入方式」。否則 macOS 可能在你回到原本的文件時還原上次手動選的輸入法，蓋過 KeyTandem 的規則。

設定位置：**系統設定 → 鍵盤 → 文字輸入 → 輸入方式旁的「編輯…」→ 所有輸入方式**，關閉 **Automatically switch to a document’s input source**。[Apple 說明](https://support.apple.com/zh-tw/guide/mac-help/mchl84525d76/mac)

確認方式：替一個 App 指定輸入法，再用 `⌃Space` 手動換到另一個。留在同一 App 時應維持你的手動選擇；離開再回來時，應依規則切回指定輸入法。

## 功能

- 優先使用 App 啟用與喚醒通知，保留每 0.5 秒的前景校正以補救漏掉的通知
- 在原有 0～3 秒時間點驗證與重試；成功或收到新切換請求時，不再保留舊重試
- 一般情況下，自動切換成功後不會蓋掉同一 App 內的手動切換
- 在管理視窗下方與選單列顯示自動切換、快捷開啟 App、快捷開啟資料夾的累計次數，與規則數量分開呈現
- 可為每條規則設定全域快捷鍵，直接開啟或切換到 App
- 設定時檢查重複或已被註冊的全域快捷鍵
- 可拖入多個資料夾並分別設定全域快捷鍵，以 Finder 快速開啟
- 使用 macOS 書籤追蹤同一磁碟中的資料夾改名或移動
- 未設定的 App 保持目前輸入法
- 選單列快速新增、切換及停用規則
- 繁體中文／简体中文／English 介面，可即時切換並記住選擇
- 登入時自動啟動
- 登入啟動需要系統批准時，顯示等待狀態與設定入口
- 設定寫入失敗時保留原有狀態並提示；讀取失敗時保留原檔案，修復後可重新讀取
- 不需要「輔助使用」權限

輸入法選單讀取各台 Mac 已啟用、可程式化選取的鍵盤輸入來源，包含鍵盤配置與輸入法，不限定 ABC 或鼠鬚管。規則以 App 為單位，不區分網站或文件；未逐一驗證所有第三方輸入法。

## 全域快捷鍵

管理視窗右上角的語言選單可選擇「繁體中文」、「简体中文」或「English」，預設保留繁體中文。切換介面語言不會修改 App／資料夾名稱、路徑、輸入法規則、快捷鍵或統計；macOS 系統對話框及系統錯誤內容仍依系統語言顯示。

App 和資料夾頁面共用頂部工具列，搜尋框會隨分頁切換，各自保留搜尋內容。App 可從「加入 App…」多選，已有規則不會被覆蓋；並排的「加入剛才的 App」按鈕可把剛才 App 設成目前輸入法。搜尋支援名稱、App 識別碼及資料夾路徑。視窗會記住位置和大小，同一次執行中關閉再打開也會保留分頁與搜尋。

快捷鍵旁的清除按鈕只清除快捷鍵，不移除規則。移除規則或資料夾快捷設定前會確認，不會刪除實際 App、資料夾或檔案。

想在 Mac 用快捷鍵啟動應用程式，可以在「管理規則…」中點擊「設定快捷鍵」，再按下由 Control、Option、Shift 或 Command 搭配一般按鍵組成的快捷鍵。設定 Mac 全域快捷鍵時，建議試試 `Control + Option + 字母或數字`。點擊錄製按鈕後按 Delete 可清除，Esc 可取消。

「資料夾快捷鍵」頁面支援從 Finder 一次拖入多個資料夾，也可使用「加入資料夾…」選擇。App 與資料夾共用衝突檢查，但不是所有其他工具的快捷鍵衝突都能偵測。

遇到系統註冊衝突、資料夾暫時不見等可恢復情況，才約每 5 秒重新檢查；條件恢復後停止計時。磁碟連接、卸載或系統喚醒時會重新檢查；等待恢復時，其他 App 結束也會觸發檢查。若只是兩個 App 規則用了同一組快捷鍵，會在規則編輯後重新檢查，不會為此持續輪詢。重新指定 App 的輸入法會保留已有快捷鍵。

## 建置

在 Mac 上安裝含 Swift 6 的 Xcode 與命令列工具：

```sh
./scripts/build-app.sh
```

成品位於 `dist/KeyTandem.app`，包含 Apple Silicon（arm64）和 Intel（x86_64）。建置不會替換「應用程式」內安裝的版本。

## 測試與診斷

執行 `swift test`。測試使用獨立暫存設定，不改動使用者規則；快捷鍵測試會短暫註冊 `Control + Option + Shift + Command + 9`，不會自動按鍵或打開其他 App。切換與喚醒測試會模擬前景 App、輸入法結果及系統通知，不會切換實際輸入法或讓電腦休眠。

輸入法診斷使用 macOS 系統日誌，記錄切換前後的輸入法 ID、App 識別碼、嘗試序號及系統返回碼，不記錄輸入文字。查詢最近 10 分鐘：

```sh
log show --last 10m --info --predicate 'process == "KeyTandem" AND category == "SwitchEngine"'
```

日誌由系統管理；輸入法變更通知不能直接判定是使用者手動切換還是系統切換。此版本保留原有重試時序，尚未宣稱修復特定 App 中的偶發切換問題。

## 開發者

LonaHom · [GitHub](https://github.com/LONAHOM23) · [YouTube](https://www.youtube.com/@LonaHom) · [小紅書](https://xhslink.cn/o/7ncB6esZNYj) · [Instagram](https://www.instagram.com/lonahom/)

## 授權

KeyTandem 採用 [MIT 授權](LICENSE)。
