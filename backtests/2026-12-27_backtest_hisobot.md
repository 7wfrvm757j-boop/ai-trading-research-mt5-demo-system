# Backtest hisoboti — 2026-12-27 (Python, birinchi o'tish)

- Fayllar: `results_2026-12-27.csv` (har strategiya × instrument × davr), `trades_2026-12-27.csv` (har bir savdo), `run_2026-12-27.txt`.
- Qayta ishga tushirish: `cd backtests/python && python3 run_all.py`.

## Asosiy xulosa
**Hech bir strategiya oldindan belgilangan mezonlardan o'tmadi** (`ACCEPTANCE_CRITERIA.md`). Shuning uchun demo forward-test yoki real hisob uchun tavsiya **yo'q**.

| Strategiya | Eng yaxshi holat | Umumiy baho |
|---|---|---|
| S01 EMA/RSI pullback | XAUUSD: TRAIN/VALID/OOS +0.07/+0.24/+0.19R, PF 1.21, p=0.22, 191 savdo | WATCHLIST (XAU); boshqalari salbiy |
| S02 Asian breakout | FX gross +0.06…+0.12R, xarajatdan keyin ≈0 | NO EDGE |
| S03 CRT H4 | US30 PF 1.24, p=0.30, davrlar beqaror | FX/XAU/BTC'da **ahamiyatli salbiy** (p<0.01) → REJECTED |
| S03 CRT D1 | — | Yahoo kunlik FX/oltin ma'lumotida soxta gap'lar → **YAROQSIZ**, MT5'da qayta sinaladi |
| S04 Sweep+BOS+FVG+Fib | Indekslarda 23–25 savdo (kam) | FX/BTC salbiy → REJECTED (H1) |
| S05 PDH/PDL sweep + OB | USDJPY ≈0 | EURUSD/GBPUSD ahamiyatli salbiy → REJECTED (H1) |

## Bu testning cheklovlari (halol ro'yxat)
1. Yahoo proxy ma'lumotlari ishlatildi, broker CFD emas. Oltin = GC=F fyuchers; indekslar = faqat birja soatlari.
2. Intraday tarix atigi ~2 yil, faqat H1. M15/M5 strategiyalar (S04, S05 asli) H1 da taxminiy sinaldi.
3. Spread o'zgarmas deb olindi (real spread kechasi va yangilikda kengayadi). Swap hisobga olinmadi (intraday strategiyalar uchun kichik).
4. Yangilik filtri backtestda yo'q.
5. Bir sham ichida SL va TP birga urilsa, SL deb olindi (konservativ).

## Keyingi qadam
MT5 MCP token ulangandan keyin: S02 EA'ni MetaQuotes-Demo real ticks bilan EURUSD, USDJPY va XAUUSD da sinash (2023-01 → 2026-12, uch davr). Keyin S01 (XAU) va S03-H4 (US30) uchun EA yozish va M15'da S04/S05.
