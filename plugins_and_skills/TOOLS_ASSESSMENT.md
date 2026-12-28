# Vositalar baholash — 2026-12-27

| Vosita | Holat | Litsenziya / narx | Qaror |
|---|---|---|---|
| MT5 terminal MCP (rasmiy, MetaQuotes) | Ishlayapti, 127.0.0.1:22346; **token kerak** | MT5 bilan bepul | ✅ Asosiy vosita. Token: `security/MCP_SETUP.md` |
| MT5 metaeditor MCP | MetaEditor yopiq → ishlamayapti | bepul | ⏳ Hozircha `MetaEditor64.exe /compile` CLI ishlatildi |
| MT5 marketdata MCP (metatrader.com) | Sinalmagan (token kerak) | bepul | ⏳ |
| Playwright + Chromium | Konteynerda o'rnatilgan | Apache-2.0 | ✅ Instagram caption'lari shu bilan o'qildi |
| Python 3.13 + pandas, NumPy | Konteynerda bor | BSD | ✅ |
| SciPy, Matplotlib | O'rnatildi (pip, PyPI rasmiy) | BSD / PSF | ✅ t-test, grafiklar |
| MetaTrader5 Python paketi | PC'da Python **yo'q** | MetaQuotes, bepul | ❌ Kerak emas: MCP tarix va tester vositalarini beradi. Ikki xil yo'l saqlanmaydi |
| vectorbt / Backtrader | O'rnatilmadi | vectorbt: Apache-2.0 + Commons Clause; Backtrader: GPL-3, deyarli yangilanmaydi | ❌ O'zimizning engine (`backtests/python/engine.py`) yetarli |
| TA-Lib / pandas-ta | O'rnatilmadi | TA-Lib C kutubxona talab qiladi; pandas-ta qo'llab-quvvatlashi beqaror | ❌ ATR, EMA, RSI o'zimizda yozilgan |
| Jupyter | O'rnatilmadi | BSD | ❌ Hozircha shart emas |
| Claude Skills | 5 ta o'z Skill'imiz (`skills/`), 12 talab qilingan mavzuni qamraydi | o'zimizniki | ✅ Tashqi trading Skill/plugin o'rnatilmadi (tekshirilmagan manbalar) |

12 ta so'ralgan Skill quyidagicha guruhlandi:
- **market-news-analysis**: #1 Forex Market Analysis, #2 Price Action, #3 SMC, #8 Economic Calendar, #11 News and Volatility.
- **trading-risk-management**: #4 Risk Management.
- **mql5-ea-development**: #5 MQL5 Development, #6 MT5 Strategy Tester.
- **strategy-backtest-verification**: #7 Backtesting and Optimization, #10 Performance Analytics, #12 Fraud and Strategy Verification.
- **trading-daily-journal**: #9 Trading Journal.

**O'rnatish:** Skill'lar hozircha loyiha ichida. Claude Code avtomatik yuklashi uchun ularni `.claude/skills/` ga nusxalash kerak (https://code.claude.com/docs/en/plugins/install).

# 2026-12-29: terminal uchun moslik tahlili

| Vosita | XAUUSD | MT5 | Claude Code | Ochiq kod | Narx | Xavf | Real ma'lumot | Qanday sinash | Qaror |
|---|---|---|---|---|---|---|---|---|---|
| O'z terminalimiz + `TAI_Bridge` | ha | ha | ha | o'zimizniki | bepul | past: order yubormaydi | MT5 | 14 test + 7 broker tekshiruvi | ✅ O'rnatildi |
| MT5 rasmiy MCP (build 6416) | ha | ha | ha | yo'q | bepul | o'rta: savdo vositalari bor | MT5 | token bilan ro'yxatni o'qish | ⏳ Token yo'q (HTTP 401) |
| leeroyanesu/metatrader-mcp-server | ha | ha | ha | MIT | bepul | **yuqori**: login/parolni buyruqda so'raydi, savdo ochadi | MT5 | demo, investor parol | ❌ Python va parol kerak, ko'prigimiz yetarli |
| OpenTerminalUI | qisman | yo'q | MCP bor | MIT | bepul | o'rta: katta dastur | aksiya, xomashyo; MT5 emas | alohida mashina | ❌ Asosan aksiyalar uchun |
| flukelaster/ai-trading-agent | ha | ha | API orqali | kodi ochiq, litsenziyasi "Private" | Claude API pulli | yuqori | MT5 | — | ❌ Litsenziya yo'q, pulli API |
| cubexch/ai-fund | yo'q | yo'q | ha | MIT deb yozilgan | bepul | o'rta | kripto | — | ❌ Oltin/MT5 emas |
| AmaLS367/TradeMcp | yo'q | yo'q | ha | GPL-3.0 | bepul | o'rta | kripto | — | ❌ Oltin/MT5 emas |
| Arwaz Az: Backtest Audit, Bot Health Monitor, Account Connector, Risk Manager | ha | ha | ha | yo'q | bepul, shaxsiy ma'lumot evaziga | noma'lum: kod ko'rilmagan | MT5 | avval kodini ko'rish | ❌ Hozircha: shaxsiy ma'lumot so'raydi. Bir xil ishlar o'zimizda bor |

Tashqi plagin yoki Skill o'rnatilmadi. Terminal paketsiz, faqat Node 26 bilan ishlaydi.

**Arwaz Az saytidan olingan va bizda ishlatilgan g'oyalar:** strategiya brokerga emas, risk qatlamiga niyat yuboradi; risk limitlari kod, ularni AI o'zgartira olmaydi; bitta ma'lumot va bitta xarajat modeli; avtomatik rad etish darvozalari; xarajat oshirilganda qayta sinash; eskirgan ma'lumot va takror orderdan himoya; "ma'lumot necha soniya oldingi" ekanini ko'rsatish.
