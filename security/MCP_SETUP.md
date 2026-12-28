# MT5 MCP ulash — foydalanuvchi uchun qadamlar

Manba: https://www.metatrader5.com/en/terminal/help/mcp_and_ai/configuration (2026-12-27 da o'qildi).

## Rasmiy serverlar
| Server | Manzil | Vazifa |
|---|---|---|
| terminal | `http://127.0.0.1:22346/mcp` | Order'lar, hisob, grafiklar, tarix (`get_chart_history`, `get_chart_ticks_history`), Strategy Tester (`tester_prepare_config`, `tester_run_backtest`, `tester_get_report`), iqtisodiy kalendar, jurnallar |
| metaeditor | `http://127.0.0.1:22345/mcp` | MQL5 fayllar, `compile_file`, `syntax_check`, `build_project` (MetaEditor ochiq bo'lishi kerak) |
| marketdata | `https://www.metatrader.com/mcp` | MetaTrader.com bozor ma'lumoti, yangiliklar, kalendar |

Autentifikatsiya: `Authorization: Bearer <token>`.

**Holat (2026-12-28, tekshirildi):** terminal MCP server ishlayapti (`MCP started on 127.0.0.1:22346`, port tinglanmoqda), lekin
**token yo'q** — `MT5_MCP_TOKEN` (User) o'rnatilmagan, `.mcp.json`da `terminal` bloki yo'q → har bir so'rov **HTTP 401**.
API Key faqat MT5 oynasida (GUI) yaratiladi; foydalanuvchi kompyuter oldida emas, shuning uchun bu qadam kutilmoqda.
metaeditor MCP (22345) ishlamayapti — MetaEditor oynasi yopiq.

**Vaqtinchalik yechim (ishlayapti):** MCP o'rniga terminal/MetaEditor buyruq qatori va MQL5 kodi —
`terminal64.exe /config:<ini>` (Strategy Tester va grafikka EA/script qo'yish), `MetaEditor64.exe /compile`,
`TAI_Snapshot.mq5` (hisob, narx, tarix, kalendar — faqat o'qish). Batafsil: `security/MT5_CONTROL_STATUS.md`.

Token paydo bo'lgandan keyin: `tools/import_mt5_token_from_clipboard.ps1` (MT5 → MCP → Copy bosilgandan keyin)
→ `tools/mcp_call.ps1 -Info` → `-List`.

## Siz bajaradigan 2 ta qadam (token chatga yozilmaydi)
1. MT5 → **Tools → Options → MCP**: "Enable internal server" yoqilgan bo'lsin. **API Key → Generate**, keyin **Copy**.
2. O'z PowerShell oynangizda (Claude'ga emas) quyidagini ishga tushiring. `<TOKEN>` o'rniga nusxalangan kalitni qo'ying:
   ```powershell
   [Environment]::SetEnvironmentVariable('MT5_MCP_TOKEN','<TOKEN>','User')
   ```
   Shundan keyin Claude so'rovlarni `$env:MT5_MCP_TOKEN` orqali yuboradi; qiymat hech qayerda chiqarilmaydi.

Ixtiyoriy: kompyuteringizdagi lokal Claude Code uchun loyiha papkasiga `.mcp.json` qo'yish mumkin (yuqoridagi rasmiy namuna). Bu fayl token saqlaydi — git'ga qo'shmang.
