# S03 — Candle Range Theory (CRT)

*Hujjat sanasi: 2026-12-27 · versiya 0.1*

**Manba:** propfirmalar_, reel DhcLjl7KcNi. Qoidalar caption'dan so'zma-so'z olindi (`instagram_analysis/` ga qarang).
**Toifa:** Reversal / Price Action / Liquidity sweep. **TF:** caption'da yo'q → H4 va D1 sinaldi.

**Qoidalar**
- C1 = oldingi sham (diapazon). C2: low < C1.low, close C1 ichida (C1.low < close < C1.high) va C2.high ≤ C1.high → LONG.
- Entry: C2 yopilgandan keyin keyingi sham open'ida.
- SL = C2.low (dum ostida). TP = C1.high.
- C3 yopilganda (1 sham) SL/TP urilmagan bo'lsa chiqiladi — caption: "3-sham ko'pincha tepaga yuradi".
- Short — teskari. C2 diapazondan tashqarida yopilsa: savdo yo'q.

## Backtest (Python, mustaqil tekshiruv)

**Ma'lumot:** Yahoo Finance H1, taxminan 2 yil (2024-03 → 2026-12). XAUUSD = COMEX GC=F fyuchers; US30/NAS100/US500 = naqd indekslar, faqat birja soatlari. Bu broker CFD narxlari EMAS. MT5 real-tick testi hali o'tkazilmagan.
**Xarajat:** har savdoda round-trip spread+komissiya+slippage, narxga proporsional (EURUSD 1.5 pip, XAU 0.45$, BTC 40$ ekvivalenti); cost > risk/3 bo'lgan savdo o'tkazib yuboriladi.
**Bo'linish:** TRAIN 50% / VALID 25% / OOS 25% (vaqt bo'yicha). Parametrlar OLDINDAN belgilangan, ma'lumotga moslashtirilmagan.
**R** = boshlang'ich risk birligi. Net % 0.25% risk/savdo bilan murakkab foizda.

| Instrument | Davr | Savdolar | Win% | PF | Exp R (net) | Exp R (gross) | p | Net % | MaxDD % | Ket-ket zarar |
|---|---|---|---|---|---|---|---|---|---|---|
| EURUSD | ALL | 821 | 43 | 0.53 | -0.226 | -0.091 | 0.000 | -37.2 | 37.2 | 9 |
| EURUSD | TRAIN | 409 | 45 | 0.58 | -0.193 | -0.066 | 0.000 | -18.0 | 18.2 | 9 |
| EURUSD | VALID | 217 | 41 | 0.55 | -0.215 | -0.084 | 0.000 | -11.1 | 11.3 | 9 |
| EURUSD | OOS | 195 | 39 | 0.43 | -0.306 | -0.149 | 0.000 | -13.9 | 13.9 | 7 |
| GBPUSD | ALL | 789 | 41 | 0.54 | -0.225 | -0.073 | 0.000 | -36.0 | 36.1 | 9 |
| GBPUSD | TRAIN | 409 | 43 | 0.54 | -0.226 | -0.080 | 0.000 | -20.7 | 20.9 | 9 |
| GBPUSD | VALID | 199 | 41 | 0.64 | -0.166 | -0.016 | 0.015 | -8.0 | 8.0 | 9 |
| GBPUSD | OOS | 181 | 38 | 0.43 | -0.289 | -0.120 | 0.000 | -12.3 | 12.5 | 9 |
| USDJPY | ALL | 925 | 41 | 0.56 | -0.223 | -0.116 | 0.000 | -40.4 | 40.7 | 10 |
| USDJPY | TRAIN | 454 | 42 | 0.67 | -0.162 | -0.069 | 0.001 | -16.9 | 17.2 | 9 |
| USDJPY | VALID | 244 | 36 | 0.48 | -0.291 | -0.186 | 0.000 | -16.3 | 17.1 | 10 |
| USDJPY | OOS | 227 | 43 | 0.45 | -0.271 | -0.137 | 0.000 | -14.3 | 14.7 | 10 |
| XAUUSD | ALL | 803 | 44 | 0.77 | -0.108 | -0.061 | 0.007 | -19.7 | 20.8 | 10 |
| XAUUSD | TRAIN | 411 | 44 | 0.77 | -0.105 | -0.051 | 0.059 | -10.4 | 13.2 | 8 |
| XAUUSD | VALID | 207 | 44 | 0.86 | -0.067 | -0.033 | 0.403 | -3.5 | 5.4 | 8 |
| XAUUSD | OOS | 185 | 42 | 0.69 | -0.159 | -0.116 | 0.057 | -7.2 | 9.4 | 10 |
| US30 | ALL | 284 | 47 | 1.24 | +0.094 | +0.127 | 0.304 | +6.7 | 3.9 | 8 |
| US30 | TRAIN | 158 | 46 | 0.92 | -0.033 | -0.001 | 0.692 | -1.4 | 3.9 | 8 |
| US30 | VALID | 71 | 49 | 2.07 | +0.356 | +0.394 | 0.166 | +6.4 | 2.0 | 6 |
| US30 | OOS | 55 | 47 | 1.27 | +0.120 | +0.151 | 0.613 | +1.6 | 3.2 | 6 |
| NAS100 | ALL | 246 | 50 | 0.88 | -0.042 | -0.011 | 0.483 | -2.6 | 4.4 | 9 |
| NAS100 | TRAIN | 129 | 50 | 1.01 | +0.004 | +0.033 | 0.965 | +0.1 | 4.4 | 9 |
| NAS100 | VALID | 69 | 51 | 0.84 | -0.047 | -0.015 | 0.590 | -0.8 | 2.2 | 7 |
| NAS100 | OOS | 48 | 46 | 0.67 | -0.159 | -0.125 | 0.264 | -1.9 | 3.0 | 7 |
| US500 | ALL | 261 | 49 | 0.94 | -0.021 | +0.017 | 0.731 | -1.4 | 5.9 | 9 |
| US500 | TRAIN | 133 | 47 | 0.81 | -0.072 | -0.038 | 0.386 | -2.4 | 3.8 | 9 |
| US500 | VALID | 77 | 49 | 0.77 | -0.082 | -0.035 | 0.369 | -1.6 | 2.9 | 6 |
| US500 | OOS | 51 | 57 | 1.61 | +0.205 | +0.239 | 0.239 | +2.6 | 1.5 | 8 |
| BTCUSD | ALL | 877 | 41 | 0.55 | -0.214 | -0.074 | 0.000 | -37.5 | 37.5 | 13 |
| BTCUSD | TRAIN | 436 | 42 | 0.55 | -0.213 | -0.069 | 0.000 | -20.8 | 20.8 | 9 |
| BTCUSD | VALID | 234 | 41 | 0.55 | -0.213 | -0.074 | 0.000 | -11.8 | 12.6 | 13 |
| BTCUSD | OOS | 207 | 39 | 0.56 | -0.214 | -0.082 | 0.001 | -10.6 | 10.6 | 9 |

**D1 (yaroqsiz ma'lumot, faqat ma'lumot uchun):**

| Instrument | Davr | Savdolar | Win% | PF | Exp R (net) | Exp R (gross) | p | Net % | MaxDD % | Ket-ket zarar |
|---|---|---|---|---|---|---|---|---|---|---|
| EURUSD | ALL | 1312 | 25 | 0.50 | -0.278 | -0.201 | 0.000 | -60.0 | 60.4 | 20 |
| EURUSD | TRAIN | 623 | 30 | 0.61 | -0.198 | -0.134 | 0.000 | -26.8 | 27.8 | 18 |
| EURUSD | VALID | 354 | 23 | 0.37 | -0.373 | -0.283 | 0.000 | -28.2 | 28.7 | 15 |
| EURUSD | OOS | 335 | 16 | 0.44 | -0.325 | -0.238 | 0.000 | -24.0 | 26.3 | 20 |
| GBPUSD | ALL | 1274 | 25 | 0.43 | -0.313 | -0.232 | 0.000 | -63.3 | 64.5 | 25 |
| GBPUSD | TRAIN | 622 | 27 | 0.39 | -0.338 | -0.261 | 0.000 | -41.0 | 42.3 | 25 |
| GBPUSD | VALID | 336 | 23 | 0.37 | -0.356 | -0.274 | 0.000 | -26.0 | 26.0 | 17 |
| GBPUSD | OOS | 316 | 23 | 0.59 | -0.217 | -0.131 | 0.021 | -16.0 | 18.4 | 14 |
| USDJPY | ALL | 1269 | 25 | 0.44 | -0.293 | -0.227 | 0.000 | -60.8 | 61.8 | 32 |
| USDJPY | TRAIN | 618 | 31 | 0.59 | -0.201 | -0.144 | 0.000 | -27.0 | 30.0 | 14 |
| USDJPY | VALID | 312 | 21 | 0.30 | -0.379 | -0.295 | 0.000 | -25.7 | 25.8 | 17 |
| USDJPY | OOS | 339 | 16 | 0.31 | -0.382 | -0.315 | 0.000 | -27.7 | 27.7 | 32 |
| XAUUSD | ALL | 817 | 44 | 0.90 | -0.047 | -0.019 | 0.275 | -9.5 | 12.7 | 10 |
| XAUUSD | TRAIN | 315 | 43 | 0.85 | -0.064 | -0.038 | 0.264 | -5.0 | 7.2 | 10 |
| XAUUSD | VALID | 204 | 44 | 0.87 | -0.059 | -0.030 | 0.452 | -3.0 | 6.8 | 8 |
| XAUUSD | OOS | 298 | 45 | 0.96 | -0.021 | +0.008 | 0.809 | -1.7 | 5.2 | 10 |
| US30 | ALL | 1028 | 44 | 0.84 | -0.077 | -0.056 | 0.038 | -18.2 | 22.6 | 14 |
| US30 | TRAIN | 562 | 44 | 1.01 | +0.003 | +0.022 | 0.962 | +0.1 | 5.6 | 9 |
| US30 | VALID | 219 | 43 | 0.53 | -0.228 | -0.205 | 0.000 | -11.8 | 12.3 | 14 |
| US30 | OOS | 247 | 47 | 0.73 | -0.123 | -0.103 | 0.046 | -7.4 | 8.4 | 8 |
| NAS100 | ALL | 806 | 44 | 0.71 | -0.138 | -0.117 | 0.000 | -24.5 | 25.5 | 9 |
| NAS100 | TRAIN | 422 | 44 | 0.71 | -0.138 | -0.116 | 0.011 | -13.7 | 14.2 | 7 |
| NAS100 | VALID | 207 | 47 | 0.71 | -0.123 | -0.104 | 0.067 | -6.2 | 6.2 | 9 |
| NAS100 | OOS | 177 | 41 | 0.69 | -0.156 | -0.134 | 0.069 | -6.7 | 7.5 | 5 |
| US500 | ALL | 981 | 47 | 0.88 | -0.058 | -0.031 | 0.126 | -13.6 | 18.6 | 16 |
| US500 | TRAIN | 552 | 46 | 0.92 | -0.039 | -0.013 | 0.462 | -5.5 | 10.2 | 7 |
| US500 | VALID | 215 | 45 | 0.59 | -0.194 | -0.161 | 0.002 | -9.9 | 10.7 | 16 |
| US500 | OOS | 214 | 50 | 1.07 | +0.029 | +0.055 | 0.749 | +1.4 | 5.4 | 7 |
| BTCUSD | ALL | 995 | 46 | 0.98 | -0.008 | +0.054 | 0.834 | -2.4 | 7.2 | 9 |
| BTCUSD | TRAIN | 471 | 45 | 0.99 | -0.005 | +0.060 | 0.938 | -0.8 | 5.9 | 9 |
| BTCUSD | VALID | 266 | 48 | 1.00 | +0.002 | +0.059 | 0.980 | +0.0 | 4.7 | 6 |
| BTCUSD | OOS | 258 | 47 | 0.95 | -0.024 | +0.037 | 0.710 | -1.6 | 3.6 | 7 |

## Xulosa

**Xulosa:** H4'da FX, XAU va BTC bo'yicha **statistik ahamiyatli salbiy** (p<0.01, PF 0.43–0.77, ~800–900 savdo). Gross expectancy ham salbiy, ya'ni muammo faqat xarajatda emas. Faqat US30 H4 musbat (PF 1.24, p=0.30), lekin VALID va OOS bir-biriga zid. D1 natijalari **yaroqsiz**: Yahoo kunlik FX/oltin barlarida soxta gap'lar topildi; D1 MT5 broker ma'lumotida qayta sinaladi. **Holat: REJECTED (so'zma-so'z shaklida, FX/XAU/BTC H4). US30 H4 — WATCHLIST.**
