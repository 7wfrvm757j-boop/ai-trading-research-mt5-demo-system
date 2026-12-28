# MT5 MCP ulash — foydalanuvchi uchun qadamlar

Manba: https://www.metatrader5.com/en/terminal/help/mcp_and_ai/configuration (2026-12-27 da o'qildi).

## Rasmiy serverlar
| Server | Manzil | Vazifa |
|---|---|---|
| terminal | `http://127.0.0.1:22346/mcp` | Order'lar, hisob, grafiklar, tarix (`get_chart_history`, `get_chart_ticks_history`), Strategy Tester (`tester_prepare_config`, `tester_run_backtest`, `tester_get_report`), iqtisodiy kalendar, jurnallar |
| metaeditor | `http://127.0.0.1:22345/mcp` | MQL5 fayllar, `compile_file`, `syntax_check`, `build_project` (MetaEditor ochiq bo'lishi kerak) |
| marketdata | `https://www.metatrader.com/mcp` | MetaTrader.com bozor ma'lumoti, yangiliklar, kalendar |

Autentifikatsiya: `Authorization: Bearer <token>`.

**Holat:** terminal server ishlayapti (`MCP started on 127.0.0.1:22346`). Token berilmagani uchun 401 qaytaryapti. metaeditor server ishlamayapti, chunki MetaEditor yopiq.

## Siz bajaradigan 2 ta qadam (token chatga yozilmaydi)
1. MT5 → **Tools → Options → MCP**: "Enable internal server" yoqilgan bo'lsin. **API Key → Generate**, keyin **Copy**.
2. O'z PowerShell oynangizda (Claude'ga emas) quyidagini ishga tushiring. `<TOKEN>` o'rniga nusxalangan kalitni qo'ying:
   ```powershell
   [Environment]::SetEnvironmentVariable('MT5_MCP_TOKEN','<TOKEN>','User')
   ```
   Shundan keyin Claude so'rovlarni `$env:MT5_MCP_TOKEN` orqali yuboradi; qiymat hech qayerda chiqarilmaydi.

Ixtiyoriy: kompyuteringizdagi lokal Claude Code uchun loyiha papkasiga `.mcp.json` qo'yish mumkin (yuqoridagi rasmiy namuna). Bu fayl token saqlaydi — git'ga qo'shmang.
