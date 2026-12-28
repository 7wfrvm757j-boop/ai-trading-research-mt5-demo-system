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
