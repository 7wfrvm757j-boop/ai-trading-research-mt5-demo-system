# S04 — Liquidity sweep + BOS + FVG + Fibonacci golden pocket

*Hujjat sanasi: 2026-12-27 · versiya 0.1*

**Manba:** ________jmw, reel Dhahxd6BCe9. 4 shart caption'dan olindi. TP, SL va TF berilmagan. **Qizil bayroq:** muallif pullik indikator sotadi.
**Toifa:** SMC / Reversal. **TF:** H1.

**Qoidalar**
1. Sweep: sham dumi oxirgi tasdiqlangan swing low'dan pastga o'tadi, lekin close undan yuqorida (fractal 2/2, look-ahead'siz tasdiqlanadi).
2. BOS: 12 sham ichida close oxirgi swing high'dan yuqorida yopiladi.
3. FVG: sweep→BOS oyog'ida bullish 3-sham gap bor (low[j+1] > high[j−1]).
4. Fib: limit entry = oyoqning 0.618 retracement darajasida, 12 sham amal qiladi.
- SL = sweep low − 5% oyoq. TP = 2R (oldindan tanlangan). Short — teskari.

## Backtest (Python, mustaqil tekshiruv)

**Ma'lumot:** Yahoo Finance H1, taxminan 2 yil (2024-03 → 2026-12). XAUUSD = COMEX GC=F fyuchers; US30/NAS100/US500 = naqd indekslar, faqat birja soatlari. Bu broker CFD narxlari EMAS. MT5 real-tick testi hali o'tkazilmagan.
**Xarajat:** har savdoda round-trip spread+komissiya+slippage, narxga proporsional (EURUSD 1.5 pip, XAU 0.45$, BTC 40$ ekvivalenti); cost > risk/3 bo'lgan savdo o'tkazib yuboriladi.
**Bo'linish:** TRAIN 50% / VALID 25% / OOS 25% (vaqt bo'yicha). Parametrlar OLDINDAN belgilangan, ma'lumotga moslashtirilmagan.
**R** = boshlang'ich risk birligi. Net % 0.25% risk/savdo bilan murakkab foizda.

| Instrument | Davr | Savdolar | Win% | PF | Exp R (net) | Exp R (gross) | p | Net % | MaxDD % | Ket-ket zarar |
|---|---|---|---|---|---|---|---|---|---|---|
| EURUSD | ALL | 92 | 27 | 0.62 | -0.312 | -0.188 | 0.033 | -7.0 | 7.3 | 15 |
| EURUSD | TRAIN | 46 | 28 | 0.66 | -0.273 | -0.164 | 0.187 | -3.1 | 4.9 | 13 |
| EURUSD | VALID | 23 | 13 | 0.29 | -0.710 | -0.574 | 0.007 | -4.0 | 4.2 | 12 |
| EURUSD | OOS | 23 | 39 | 1.01 | +0.007 | +0.148 | 0.983 | +0.0 | 1.7 | 4 |
| GBPUSD | ALL | 91 | 30 | 0.68 | -0.260 | -0.121 | 0.075 | -5.8 | 7.7 | 13 |
| GBPUSD | TRAIN | 46 | 17 | 0.34 | -0.616 | -0.479 | 0.001 | -6.9 | 6.9 | 11 |
| GBPUSD | VALID | 24 | 46 | 1.34 | +0.216 | +0.336 | 0.507 | +1.3 | 1.1 | 4 |
| GBPUSD | OOS | 21 | 38 | 0.96 | -0.026 | +0.143 | 0.937 | -0.1 | 1.1 | 4 |
| USDJPY | ALL | 75 | 36 | 0.99 | -0.005 | +0.072 | 0.976 | -0.1 | 3.3 | 10 |
| USDJPY | TRAIN | 39 | 36 | 1.02 | +0.013 | +0.077 | 0.955 | +0.1 | 2.5 | 7 |
| USDJPY | VALID | 16 | 38 | 1.02 | +0.013 | +0.087 | 0.973 | +0.0 | 0.8 | 3 |
| USDJPY | OOS | 20 | 35 | 0.92 | -0.056 | +0.050 | 0.868 | -0.3 | 1.4 | 5 |
| XAUUSD | ALL | 63 | 33 | 0.95 | -0.034 | -0.002 | 0.849 | -0.6 | 3.3 | 7 |
| XAUUSD | TRAIN | 31 | 32 | 0.89 | -0.074 | -0.032 | 0.774 | -0.6 | 2.4 | 7 |
| XAUUSD | VALID | 12 | 33 | 0.97 | -0.019 | +0.000 | 0.965 | -0.1 | 1.0 | 4 |
| XAUUSD | OOS | 20 | 35 | 1.03 | +0.018 | +0.044 | 0.957 | +0.1 | 1.0 | 4 |
| US30 | ALL | 25 | 28 | 0.78 | -0.164 | -0.146 | 0.573 | -1.0 | 2.7 | 8 |
| US30 | TRAIN | 14 | 21 | 0.57 | -0.353 | -0.331 | 0.361 | -1.2 | 1.3 | 4 |
| US30 | VALID | 7 | 14 | 0.33 | -0.586 | -0.571 | 0.222 | -1.0 | 1.5 | 6 |
| US30 | OOS | 4 | 75 | 5.84 | +1.236 | +1.250 | 0.199 | +1.2 | 0.3 | 1 |
| NAS100 | ALL | 23 | 43 | 1.41 | +0.272 | +0.286 | 0.461 | +1.6 | 0.8 | 3 |
| NAS100 | TRAIN | 11 | 45 | 1.29 | +0.201 | +0.215 | 0.714 | +0.5 | 0.8 | 3 |
| NAS100 | VALID | 9 | 33 | 1.19 | +0.133 | +0.147 | 0.834 | +0.3 | 0.8 | 3 |
| NAS100 | OOS | 3 | 67 | 3.51 | +0.947 | +0.960 | 0.458 | +0.7 | 0.3 | 1 |
| US500 | ALL | 25 | 28 | 0.89 | -0.079 | -0.055 | 0.808 | -0.5 | 2.1 | 6 |
| US500 | TRAIN | 9 | 22 | 0.61 | -0.313 | -0.292 | 0.523 | -0.7 | 1.0 | 4 |
| US500 | VALID | 8 | 25 | 1.01 | +0.008 | +0.031 | 0.991 | +0.0 | 1.0 | 4 |
| US500 | OOS | 8 | 38 | 1.15 | +0.097 | +0.125 | 0.865 | +0.2 | 1.0 | 4 |
| BTCUSD | ALL | 112 | 27 | 0.60 | -0.338 | -0.197 | 0.009 | -9.1 | 10.7 | 15 |
| BTCUSD | TRAIN | 62 | 34 | 0.84 | -0.123 | +0.016 | 0.500 | -1.9 | 3.4 | 7 |
| BTCUSD | VALID | 23 | 17 | 0.34 | -0.612 | -0.478 | 0.019 | -3.5 | 3.6 | 11 |
| BTCUSD | OOS | 27 | 19 | 0.37 | -0.598 | -0.444 | 0.016 | -4.0 | 4.9 | 15 |

## Xulosa

**Xulosa:** FX/BTC'da salbiy (EURUSD, GBPUSD, BTC p<0.08). Indekslarda savdolar juda kam (23–25), statistik xulosa qilib bo'lmaydi. **Holat: REJECTED (H1).** M15/M5 da MT5 real-tick bilan qayta sinash mumkin, chunki SMC odatda past TF'da talqin qilinadi.
