# 心伴 Sound Companion

NFC 聲音療癒娃娃的 Web App 原型：領取心伴、養育成長、用實體娃娃的 NFC 打卡收集明信片、足跡星球、朋友與貓頭鷹郵局、生活履歷與年度歷程。

## 檔案

| 檔案 | 說明 |
|---|---|
| `index.html` | App 本體（獨立網址版）。不在 claude.ai 裡打開時，用 email 帳號登入雲端資料庫；也可以改用「本機測試模式」。 |
| `claude-artifact.html` | 同一份程式的 claude.ai Artifact 版（沒有 `<html>` 外框，由 claude.ai 包裝）。 |
| `home-bgm.mp3` | 首頁背景音樂「Cozy Home Loop」。 |
| `land50m.json`、`land10m.json` | 足跡星球用的 Natural Earth 陸地資料（50m／10m）。 |
| `home-bgm.mp3`、`bgm-fresh-morning-calm.mp3`、`bgm-garden-party.mp3` | 小屋的背景音樂，三首依序輪流播放（播完換下一首，下次打開從上次那首接著播） |
| `CHANGELOG.md` | 版本紀錄與更新步驟 |
| `sw.js` | 把網頁存進手機，沒網路也能打開、打卡 |
| `manifest.webmanifest`、`icon-*.png` | 加到主畫面時的名稱「心伴」與圖示 |
| `supabase/` | 雲端資料庫（Supabase）的建表 SQL：心伴 ID 登記、撿到心伴通知。 |
| `.nojekyll` | 讓 GitHub Pages 原樣提供檔案。 |

## 用 GitHub Pages 開成測試網址

1. 到這個 repo 的 **Settings → Pages**。
2. **Source** 選 **Deploy from a branch**，Branch 選 `main`、資料夾 `/ (root)`，按 **Save**。
3. 約一分鐘後會出現網址 `https://xlong928.github.io/Soul/sound-companion/`，用手機打開就能測。

GitHub Pages 是 https，所以可以用手機定位；Android 手機的 Chrome 還能讀真的 NFC 貼紙。

## 軟體版本

- 目前版本：**v1.0.0**（2026-12-02）。App 選單最下方「版本・更新紀錄」可以看版本和更新內容，登入畫面下方也會顯示版本。
- 每次正式更新都要記錄，步驟寫在 [CHANGELOG.md](CHANGELOG.md)。

## iPhone 測試人員：加到主畫面

1. 用 **Safari** 打開 https://xlong928.github.io/Soul/sound-companion/ ，登入或註冊。
2. 點下方的「分享」按鈕 →「加入主畫面」→ 名稱會是「心伴」→「加入」。
3. 之後從主畫面的心伴圖示打開。它會用 Safari 開啟，和 NFC 貼紙打開的是同一個地方，登入和打卡紀錄都在一起。

## 沒有網路時

- 只要在有網路的地方打開過一次，網頁、地圖、音樂就會存進手機。之後沒有網路也打得開，用上次登入的帳號啟動。
- **可以做**：感應自己的心伴打卡（定位用 GPS，沒網路時可能要等一兩分鐘，請到戶外）、看明信片、摸摸頭、聽音頻。
- **等連上網路自動補送**：孵化（出生時間照實際時間記）、改名、通知主人。設定頁會顯示「有 N 筆資料等連上網路後補送」。
- **需要網路**：領取心伴、確認感應到的是不是別人的心伴。
- **iPhone 注意**：Safari 會清掉 7 天以上沒打開的網站資料（包含存進手機的網頁和打卡紀錄）。出國前請在有網路時打開一次，平常也建議每週至少打開一次。

## 直接打卡與實體娃娃訂購

- **直接打卡**：心伴孵化後，打卡畫面有「直接打卡〔名字〕」，不用 NFC 也能打卡。幼年、青年時直接打卡，心伴會出現在明信片裡（小孩總在父母身邊）；**成年後**直接打卡代表沒帶牠出門，明信片只有風景，之後 1 小時小屋裡的心伴會說「你自己去〇〇，沒帶我」之類的話。用 NFC 感應娃娃打卡，成年心伴也會入鏡。有實體娃娃的人也可以按鍵直接打卡（心伴不入鏡）。
- **訂購實體娃娃**：心伴成年後，小屋會出現「要不要訂製牠的實體打卡娃娃？」，「我的心伴」頁也有「訂購娃娃」。填收件人、手機、地址後送出（先不收錢）。
- **通知負責人**：訂單存進資料庫 `doll_orders`，雲端函式 `doll-order-email` 用 Resend 寄信給負責人（心伴 ID、種類、名字、出生時間、NFC 寫入網址、收件資料）。寄信失敗或還沒設定時，下次打開 App 會自動補寄。
- **娃娃啟用**：收到娃娃後第一次感應（Android 打卡畫面感應，或 iPhone 靠近貼紙開啟網址），「我的心伴」頁顯示「已啟用」。之後仍可按鍵直接打卡，只是心伴不入鏡。
- **負責人後台**：Supabase SQL Editor 執行 `select * from admin.doll_orders order by ordered_at desc;`。寄出後在 `doll_orders` 表把 `status` 改成 `shipped`（可填 `shipped_at`、`tracking`），App 會顯示「已寄出」。

### 寄信設定（Supabase → Edge Functions → Secrets）

| 名稱 | 內容 |
|---|---|
| `RESEND_API_KEY` | Resend 的 API 金鑰（`re_` 開頭） |
| `DOLL_ORDER_TO` | 收訂單通知的信箱；Resend 未驗證網域前，只能寄到註冊 Resend 的信箱 |
| `DOLL_ORDER_FROM` | （選填）寄件人，預設 `心伴訂單 <onboarding@resend.dev>` |

名稱用底線或連字號都可以（例：`RESEND-API-KEY`）。

## 雲端帳號（Supabase）

獨立網址版接上 Supabase 專案「Sound Companion DB」：

- **登入**：email＋密碼。註冊時填名字。
- **領取心伴**：由資料庫依序發號（`OWL-01-000001`、`000002`…），每個 ID 只屬於一個帳號。
- **孵化、改名**：出生時間和名字存進資料庫，換手機登入也找得回來。
- **測試流水號**：資料庫保證同一個流水號只能被一個帳號綁定（App 已移除綁定工具，需要時由開發人員在資料庫綁定）。
- **NFC 打卡**：感應到的 ID 會問資料庫是不是你的心伴。
- **通知主人**：別的帳號感應到你的心伴並按「通知主人」，你登入後會在信箱收到位置（不會知道是誰撿到的）。
- **還存在手機上的資料**：心情、打卡足跡、生活履歷、明信片。

### Supabase 後台設定（測試前做一次）

- **Authentication → Sign In / Providers → Email**：測試期間可以關掉「Confirm email」，註冊後就能直接登入（內建寄信每小時只能寄很少封）。
- **Authentication → URL Configuration**：Site URL 填 `https://xlong928.github.io/Soul/sound-companion/`，Redirect URLs 也加入同一個網址。

## 測試須知

- **NFC 貼紙內容**：寫一筆「網址（URL）」紀錄，例如 `https://xlong928.github.io/Soul/sound-companion/#tap=OWL-01-000001`。舊的文字紀錄（只寫 `OWL-01-000001`）在 Android 打卡畫面也還讀得到，但 iPhone 不行。
- **Android**：Chrome 89 以上，手機設定要打開 NFC。打開 App 的打卡畫面再感應。
- **iPhone**（XS 以後）：網頁不能直接讀 NFC，改用系統的背景感應。鎖定畫面亮著時，把手機上緣靠近貼紙，點跳出的通知就會開啟 App 並感應到那隻心伴；還沒登入的話，登入後會接著感應。要一起打卡，5 分鐘內再靠近下一隻，會累積在同一次打卡。
- **製作貼紙**：用 NFC Tools 等 App 寫入一筆「網址（URL）」紀錄：`https://xlong928.github.io/Soul/sound-companion/#tap=` 加上心伴 ID。訂購娃娃的通知信裡也有這個網址。
- **日期相關功能**（長大、節日明信片、年度歷程）：直接改手機日期測試。
- **資料**：心伴 ID 在雲端資料庫；其他紀錄存在那支手機的瀏覽器。朋友、寫信等多人功能請用 claude.ai 版測。

## 測試用 NFC 流水號

測試保留段：`OWL-01-990001` 到 `OWL-01-990020`（正式發號不會用到 99 開頭）。

1. App 已移除「綁定測試流水號」工具（2026-12-02）。需要測試流水號時，請開發人員在資料庫把流水號綁定到測試帳號。
2. 用任何 NFC 寫入 App（例如 NFC Tools）在空白 NTAG213／215 貼紙寫入一筆「網址（URL）」紀錄：`https://xlong928.github.io/Soul/sound-companion/#tap=` 加上流水號。
3. 打卡時感應這張貼紙即可。沒有綁定這個流水號的帳號感應到，會出現「這不是你的心伴」，可用來測通知主人。

| 流水號 | 流水號 | 流水號 | 流水號 |
|---|---|---|---|
| OWL-01-990001 | OWL-01-990006 | OWL-01-990011 | OWL-01-990016 |
| OWL-01-990002 | OWL-01-990007 | OWL-01-990012 | OWL-01-990017 |
| OWL-01-990003 | OWL-01-990008 | OWL-01-990013 | OWL-01-990018 |
| OWL-01-990004 | OWL-01-990009 | OWL-01-990014 | OWL-01-990019 |
| OWL-01-990005 | OWL-01-990010 | OWL-01-990015 | OWL-01-990020 |

## 外部資源

- three.js r128（cdnjs）與 OrbitControls（jsDelivr）
- Google Fonts：Huninn、Fredoka

## 2026-12-02 移除的測試功能

- 「寄測試信」、測試流水號（OWL-01-990001～990020 與綁定功能）、足跡星球的金色示範足跡都已移除。
- 雲端帳號打卡一定要用手機定位（沒有「改用示範地點」）；沒開定位權限時，打卡按鈕會顯示「需要手機定位」。
- 測試用的心伴 OWL-01-000001 已刪除，正式流水號從 OWL-01-000001 重新開始發。
- 上面「測試用 NFC 流水號」一節保留作為歷史紀錄，流水號已不存在。
