# ai-trading-research-mt5-demo-system


Maqsad: dalil bilan tekshirilgan, risk nazorati bor va demo hisobda sinalgan MT5 trading tizimi. **Faqat DEMO.** Real pulga tegishli har qanday amal uchun foydalanuvchining alohida roziligi kerak.

## Holat — 2026-12-27
| Soha | Holat |
|---|---|
| MT5 | Build 6416 (PC), MetaQuotes-Demo, demo hedging, ishlayapti |
| MCP | terminal 127.0.0.1:22346 ishlayapti → **token kerak** (`security/MCP_SETUP.md`); metaeditor yopiq; marketdata sinalmagan |
| Instagram | 15 havoladan 13 post caption'i o'qildi, 2 profil 429. Video ko'rilmadi |
| Strategiyalar | 5 ta karta (S01–S05), 1 ta rad etilgan da'vo (GrokBot) |
| Backtest | Python, 8 instrument: **hech biri mezondan o'tmadi**. MT5 real-tick testi token kutmoqda |
| EA | S02 v0.1 test harness, kompilyatsiya 0 xato |
| Demo savdo | yo'q (to'g'ri qaror: tasdiqlangan strategiya yo'q) |

## Papkalar
`sources/` manbalar · `instagram_analysis/` · `strategies/` S01–S05 · `mql5/Include/TAI/` risk moduli · `expert_advisors/` · `backtests/` (python engine, natijalar, mezonlar) · `daily_reports/` · `risk_management/` · `security/` · `plugins_and_skills/` · `trading_journal/` · `demo_results/` · `indicators/` (bo'sh)

## Ma'lumotlarni qayta yuklash
Uchinchi tomon narx va kalendar ma'lumotlari (Yahoo Finance, ForexFactory) repository'ga qo'shilmagan, chunki ularning shartlari qayta tarqatishni cheklaydi. Qayta yuklash va backtestni takrorlash:
```bash
bash backtests/fetch_data.sh
cd backtests/python && python3 run_all.py
```
Natijalar ma'lumot yuklangan kunga bog'liq: Yahoo oxirgi 730 kunni beradi, shuning uchun raqamlar `results_2026-12-27.csv` dan biroz farq qiladi.
