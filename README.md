# 節氣行事曆

以**二十四節氣、農曆和台灣假日**為主的 iPhone 行事曆。不用註冊，沒有廣告，資料只存在你的手機裡。

<p>
<img src="docs/images/01-month-today.jpg" width="240" alt="月檢視，上方是冬至的節氣進度">
<img src="docs/images/02-lunar-new-year.jpg" width="240" alt="2027 年 2 月，標示立春、除夕與春節">
<img src="docs/images/03-lunar-date-picker.jpg" width="240" alt="標示農曆的選日期月曆">
</p>

## 使用方式

### 1. 看節氣與農曆

<img src="docs/images/01-month-today.jpg" width="280" alt="月檢視：上方是節氣進度，下方是當天行程">

- 最上方的藍色卡片顯示**目前的節氣**、起訖日期，以及**離下一個節氣還有幾天**。點其他日期，卡片會跟著換。
- 每一天都標示農曆。**黃底**是節氣，**橘底**是國定假日，**藍底**是今天。
- 日期右上角的**橘色數字**，是那天還沒完成的待辦數量。
- 左右滑動或按 ＜ ＞ 換月，按「今天」回到今天。

### 2. 查春節等節日

<img src="docs/images/02-lunar-new-year.jpg" width="280" alt="2027 年 2 月：立春、除夕、春節與元宵節">

- 翻到想看的月份，點一下日期，下方會顯示完整的農曆和節日，例如「農曆正月初一・春節」。
- 上方的「日、週、月、年」可以切換檢視方式。

### 3. 選日期時對照農曆

<img src="docs/images/03-lunar-date-picker.jpg" width="280" alt="選日期的月曆會標出農曆、節氣與節日">

- 新增行程、待辦、倒數或提醒時，點日期就會打開這個月曆。
- ＜ ＞ 換月，≪ ≫ 換年。點選日期後，確認下方的農曆，再按「完成」。

### 4. 新增行程

<img src="docs/images/04-day.jpg" width="280" alt="日檢視：方塊高度就是行程長度">

- 按右上角「＋」，或在日檢視直接點某個時段。
- 關掉「全天」可設定開始和結束時間；「重複」可選每天、每週、每月或每年。
- 「提示」可選開始時到 1 天前通知。第一次使用時，請允許 App 傳送通知。全天行程不會通知。
- 點行程可以修改或刪除。重複行程刪除後，所有日期都會一起移除。

### 5. 記待辦

<img src="docs/images/05-todo.jpg" width="280" alt="待辦：輸入內容、選日期、按加入">

- 在上方輸入要做的事，選好日期，按「加入」。
- 點左邊的圓圈標示完成，向左滑可以刪除。

### 6. 倒數重要日子

<img src="docs/images/06-countdown.jpg" width="280" alt="倒數：自訂的日子和未來的行程都會列出">

- 按「新增倒數」，輸入名稱和目標日期。
- 今天以後的單次行程也會自動列在這裡，旁邊標示「行程」。

### 7. 設定提醒

- 點下方的「提醒」，按「＋」輸入內容和日期。
- 打開「設定時間」，到時就會跳出通知。

## 使用前要知道

- 假日標示國定假日與傳統節日，**不包含補假和補班**，放假日請以政府公告為準。
- 資料不會自動同步到其他裝置。刪除 App 時，資料也會一起刪除。
- 需要 iOS 17 或以上版本。

有問題請到 [Issues](https://github.com/Hermeslien/solar-terms-calendar-ios/issues) 回報。這裡是公開的，請不要留下個人資料。

[隱私權政策](https://hermeslien.github.io/solar-terms-calendar-ios/privacy.html)

## 自行編譯

1. 用 Xcode 開啟 `SolarTerms.xcodeproj`。
2. 在 Signing & Capabilities 選擇自己的 Team。
3. 選好 iPhone，按 Run。

App 以 SwiftUI 撰寫，圖示原始檔是 `tools/icon.svg`。

## 授權

MIT
