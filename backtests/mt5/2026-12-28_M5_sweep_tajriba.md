# M5 liquidity-sweep scalper — demo tajriba (2026-12-28)

Foydalanuvchi so'rovi: M5, 0.05 lot, demo hisob, tez natija. Bu **qabul mezonidan o'tmagan tajriba**.

## Backtest (MT5, M1 OHLC, depozit 3000, 0.05 lot)
- Boshlang'ich parametrlar (lookback 12, RR 2, 1 soat time-exit), 2026-09-01…12-27: 53 savdo, PF 0.71, **−149.90 USD**.
- Optimizatsiya 160 variant, TRAIN 2026-06-01…11-30, FORWARD 2026-12-01…12-27 (kompleks kriteriy):
  - TRAIN'da foydali: 32/160. TRAIN va FORWARD ikkalasida foydali: **1/160** (p156: +405 / +24.9, 16 savdo).
  - TRAIN bo'yicha eng yaxshi p116 (lookback 6, RR 3, 24 bar): TRAIN +431 (149 savdo, PF 1.28, DD 8.5%), FORWARD −11.15 (15 savdo).
- Xulosa: statistik ustunlik ko'rinmaydi; natija tasodifiy shovqindan farqlanmaydi. Yiliga ~+800 USD tartibida (TRAIN), kuniga +1000 USD emas.

## Demo ishga tushirildi (tajriba)
Parametrlar: lookback 6, RR 3, time-exit 24 bar, M15 EMA50/200 bias, 0.05 lot, savdo riski ≤0.8% (≈24 USD), kunlik zarar limiti 3% (90 USD), kuniga ≤10 savdo, faqat DEMO, faqat XAUUSD, SL har doim.
Jurnal: `Common\Files\TAI_scalp_journal.csv`.
