# OneForAll 繁體中文語言包

獨立 `OneForAll_zhTW` 語言包，保留原版 OneForAll。現行版本 **1.0.12**，對應 **OneForAll 6.8.1／WoW Forever 1.60.1**。未核實的專有名稱保留英文。

## 日常更新

需要 Windows 內置 PowerShell 5.1、Node.js/npm；同步 Git 另需 Git。雙擊按鈕直接使用 Windows 的 PowerShell 絕對路徑，不依賴 `pwsh` 或 Codex 自帶環境。首次驗證會用 `npm ci --ignore-scripts` 安裝鎖定版本的 Fengari。工具亦相容 PowerShell 7。

1. 正式來源只改 `OneForAll_zhTW/`。更新上游時，先按更新技能檢查翻譯、遊戲畫面及未測功能。
2. 新版在 TOC 更新版本號、`CHANGES.txt` 寫改動，加入對應 `REVIEW-<版本>.txt` 及 `releases/<版本>.md`。在 `release.config.json` 更新已核對的上游版本、Interface、遊戲版本。
3. 雙擊 **Prepare-Release.cmd**，驗證及打包，完全不會上傳。首次在 `release.local.json` 設定原版 OneForAll 的實際資料夾；本機設定不入 Git。
4. 雙擊 **Update-All.cmd**：驗證 → 打包 → Git commit/push → CurseForge 上傳。首次在安全輸入欄貼 Token。CurseForge 審核通過後仍需你到後台手動發布。

| 按鈕 | 功能 |
|---|---|
| `Prepare-Release.cmd` | 驗證及打包，不上傳 |
| `Setup-CurseForge.cmd` | 首次儲存或更換 CurseForge Token |
| `Update-CurseForge.cmd` | 驗證、打包、上傳，不改 Git |
| `Sync-Git.cmd` | 提交允許的來源檔案並推送專用分支 |
| `Update-All.cmd` | 驗證、打包、Git 同步及 CurseForge 上傳 |

輸出在 `output/releases/<版本>/`，包括 ZIP、SHA256 及可檢閱的 `curseforge-metadata.json`。重跑會核對已有 ZIP 與來源，完全一致才重用；若來源已改，請升版本，舊 ZIP 不會被覆寫。遊戲檔案不會由這些工具自動安裝或修改。

命令列等價操作：

```powershell
powershell.exe -NoProfile -File tools/Release.ps1
powershell.exe -NoProfile -File tools/Release.ps1 -Upload
powershell.exe -NoProfile -File tools/Release.ps1 -Upload -SyncGit
```

## CurseForge

固定專案 **1835763**。上傳 metadata 設定 `isMarkedForManualRelease: true`；依賴為原版 [OneForAll - Forever](https://www.curseforge.com/wow/addons/oneforall-forever)（1714201，requiredDependency）。支援版本依上游頁面核實為 `1.60.1`，透過官方 `gameVersionNames` 欄位提交。

在 [API Tokens](https://www.curseforge.com/account/api-tokens) 建立 Token，再執行 `Setup-CurseForge.cmd`，貼到本機安全輸入欄。不要把 Token 貼在聊天、JSON 設定或 Git。Token 以 Windows DPAPI 儲存在 `.local/curseforge-token.clixml`，綁定目前 Windows 帳戶及電腦；換電腦後重新設定。Git 登入與 CurseForge Token 是兩套獨立認證。

API 請求只送往固定 HTTPS `wow.curseforge.com`，不跟隨轉址；Token 只在 `X-Api-Token` header，沒有放在網址或上傳紀錄。上傳不會自動重試。成功紀錄在 `.local/upload-1835763-<版本>.json`，相同版本會停止重複上傳。

錯誤會顯示安全處理的 HTTP 狀態及 API 說明，並存入上傳紀錄的 `failure` 欄位；不記錄原始回應或 Token。HTTP 400 等明確拒絕會標示 `rejected`；逾時、轉址或其他無法確認的失敗標示 `uncertain`，兩者均阻止自動重試。先到 [Files 後台](https://authors.curseforge.com/#/projects/1835763/files) 核實有冇收到該檔案；確認未收到後，保留舊紀錄到 `.local/upload-history/`，再重試。現有網站檔案不會被工具查刪或覆寫；首次使用前亦應檢查同版本是否已手動上傳。

依賴項目的 `projectID` 必須送 JSON 整數；工具會明確轉型，避免 API 因字串 ID 而拒絕檔案。

官方依據：[Upload API](https://support.curseforge.com/support/solutions/articles/9000197321-curseforge-upload-api)。沒有 Token 時可完整驗證及打包，但不能實測帳戶上傳／審核。

## Git

倉庫：<https://github.com/alanyu3517/OneForAll_Forever>；獨立語言包分支 **`zhtw-language-pack`**。這是獨立歷史的語言包分支，沒有合併或取代原版 `main`，亦沒有修改現有 `add-zhtw-locale`。

`Sync-Git.cmd` 只允許指定的來源、工具、基線測試資料及說明檔，檢查目前分支與 origin，使用一般 fast-forward push，沒有 force push。`output/`、舊工作檔、ZIP、node_modules、本機設定及加密 Token 均排除。不要把 `.local` 內的檔案另行加入 Git。

新電腦請直接取專用分支：

```powershell
git clone --branch zhtw-language-pack --single-branch https://github.com/alanyu3517/OneForAll_Forever.git
```

若 Git 要求登入，先用你慣用的 Git Credential Manager 完成 GitHub 登入，再重跑 `Sync-Git.cmd`。工具不會產生或儲存 GitHub Token。Git 同步失敗時，`Update-All.cmd` 會停止，未進行 CurseForge 上傳。

## 驗證

`npm run validate` 以實際上游載入程式檢查四個 Lua 語法、語系鍵聯集、格式參數、重複鍵、1.0.10 基線對照、六種語系情境及顯示作用域。上游版本變動會停止發布，需先完成對應版本審核。這些模擬驗證不能代替遊戲內測試；實測範圍在語言包內的版本報告。

`npm test` 檢查發布工具的版本解析、metadata、ZIP 完整性／來源變更拒絕、Windows Token 加密往返，以及模擬 HTTP multipart 上傳、錯誤及不重試行為；不連網、不上傳真實檔案。

`tools/Package.ps1` 改編自本機 `oneforall-zhtw-update` 技能的打包程式，逐個 ZIP entry 比對 SHA256，並在 PowerShell 5.1／7 都明確使用正斜線 ZIP 路徑。`tests/fixtures/1.0.10` 只作保留既有名稱與翻譯的回歸檢查，不會包入遊戲 ZIP。

授權 GPL-3.0-or-later；原作者 Smoergi，QuestieDB 來源及第三方授權見語言包附帶檔案。
