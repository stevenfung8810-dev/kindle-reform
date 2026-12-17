# Kindle 3 Modern OS — 混合架構與路線圖（v2.0）

## 1. 核心架構決策（2026-12-17 定案）

經過 M1–M2.5 實機驗證後，正式確認採用 **「原生 Kindle OS 閱讀 ＋ Modern OS 智慧外掛層」** 混合架構：

- **底層：Stock Kindle OS（cvm）**
  負責所有真正「看書、繁體中文排版、字典、書籤、劃線（My Clippings.txt）」的閱讀體驗。不自行重造 C/FreeType 排版引擎，避免在 2010 年 ARMv6l 硬體上重複造輪子。
- **上層：Modern OS（智慧外掛控制台）**
  位於 `/mnt/us/modern_os/`，透過 `safe_run.sh` 的 `SIGSTOP`／`SIGCONT` 暫停／喚醒機制切換：
  - 按 `Q` **1 秒內瞬回原本停住的書頁**
  - 不重啟 `framework`，**Wi-Fi SSH 全程保持連線不斷線**
  - 根目錄 `/` 維持嚴格唯讀（`ro`），零變磚風險

## 2. 已驗證的 Kindle 3（FW 3.4.3）硬體與通訊事實

- **開書交接限制**：`com.lab126.cvm` 對外 LIPC 介面只開放 `logMask`、`logLevel`、`insertKeystroke`、`xfsn`，沒有直接傳入路徑開書的 API。因此：
  - **推薦用法**：平時在原生 Kindle OS 選書與閱讀；需要 RSS 早報、AI 翻譯摘要、Obsidian 同步或 TTS 朗讀時切進 Modern OS，用完按 `Q` 瞬回書頁。
  - **選配交接**：Modern OS 內的 `My Books` 支援回主畫面並自動輸入英文書名搜尋（`evemu-event`）。
- **內建 TTS 語音介面**：`com.lab126.tts`（預設語音 `Tom`、語速 `80`）與 `com.lab126.ttsd`（`playSnippetNow`、`enqueueSnippet`、`pause2`、`unpause2`、`cancelSnippetPlayback`）可用。`lipc-hash-prop` 規定語法為 `{ text = "..." }`（鍵名不加引號，用 `=` 而非 `:`）。
- **輸入裝置**：`/dev/input/event0`（QWERTY 鍵盤與兩側翻頁鍵）與 `/dev/input/event1`（五向鍵與中央確認鍵 `KEY_F24`），直接讀取原始 16-byte Linux 核心事件（避開 `evtest` 管線 4KB 緩衝凍結）。

## 3. 里程碑進度

- **M1（已完成，`v0.3.1-m1`）**：五層防變磚架構、`safe_run.sh` 看門狗、即時 16-byte 按鍵讀取、1 秒 `cvm` 暫停／喚醒瞬回。
- **M2（已完成，`v0.4.1-m2`）**：雙輸入裝置（`event0`＋`event1`）FIFO 合併、五向鍵反白游標選單、翻頁鍵支援、`FBInk` 破折號防呆與整頁單次渲染。
- **M2.5 / v0.6（混合架構轉型）**：確認原生閱讀器分工、`/mnt/us/documents/` 真實書庫掃描、內建 TTS 語音控制台（`v0.6.1`）。
- **下一步外掛規劃（依優先順序）**：
  1. **Obsidian 雙向整合**：自動解析 `/mnt/us/documents/My Clippings.txt` 匯回 SecondBrain；反向把 Obsidian 筆記轉成乾淨原生格式推進 Kindle。
  2. **RSS / AI 每日繁中早報**：電腦或雲端排程抓取文章與 AI 繁中摘要，自動推送到 Kindle 原生書庫。
  3. **AI 翻譯與重點卡**：連上 Wi-Fi 時由 Modern OS 顯示簡短翻譯、單字卡或每日閱讀統計，並支援一鍵用 TTS 朗讀。
