# S01 — EMA50/EMA200 trend + RSI pullback

*Hujjat sanasi: 2026-12-27 · versiya 0.1*

**Manba:** tradingversehub, reel Dhcd236tVPe (caption). Caption faqat ish jarayonini beradi: EMA200, EMA50, RSI, S/R, struktura. **Quyidagi aniq qoidalar bizniki** (operationalization), muallifniki emas.
**Toifa:** Trend following / Pullback / Indicator-based. **TF:** H1. **Instrumentlar:** hammasi.

**Qoidalar**
- Trend (long): EMA50 > EMA200 va close > EMA200. Short — teskari.
- Entry (long): RSI(14) 40 ni pastdan yuqoriga kesib o'tgan yopilgan sham → keyingi sham open'ida market.
- Entry (short): RSI(14) 60 ni yuqoridan pastga kesib o'tganda.
- SL = 1.5 × ATR(14). TP = 2R. Bir vaqtda bitta pozitsiya.

## Backtest (Python, mustaqil tekshiruv)

**Ma'lumot:** Yahoo Finance H1, taxminan 2 yil (2024-03 → 2026-12). XAUUSD = COMEX GC=F fyuchers; US30/NAS100/US500 = naqd indekslar, faqat birja soatlari. Bu broker CFD narxlari EMAS. MT5 real-tick testi hali o'tkazilmagan.
**Xarajat:** har savdoda round-trip spread+komissiya+slippage, narxga proporsional (EURUSD 1.5 pip, XAU 0.45$, BTC 40$ ekvivalenti); cost > risk/3 bo'lgan savdo o'tkazib yuboriladi.
**Bo'linish:** TRAIN 50% / VALID 25% / OOS 25% (vaqt bo'yicha). Parametrlar OLDINDAN belgilangan, ma'lumotga moslashtirilmagan.
**R** = boshlang'ich risk birligi. Net % 0.25% risk/savdo bilan murakkab foizda.

| Instrument | Davr | Savdolar | Win% | PF | Exp R (net) | Exp R (gross) | p | Net % | MaxDD % | Ket-ket zarar |
|---|---|---|---|---|---|---|---|---|---|---|
| EURUSD | ALL | 296 | 33 | 0.82 | -0.136 | -0.037 | 0.108 | -9.8 | 17.6 | 17 |
| EURUSD | TRAIN | 145 | 32 | 0.85 | -0.116 | -0.021 | 0.338 | -4.2 | 5.7 | 16 |
| EURUSD | VALID | 78 | 18 | 0.34 | -0.607 | -0.516 | 0.000 | -11.2 | 11.7 | 17 |
| EURUSD | OOS | 73 | 49 | 1.53 | +0.326 | +0.444 | 0.090 | +6.1 | 2.2 | 5 |
| GBPUSD | ALL | 281 | 31 | 0.72 | -0.223 | -0.114 | 0.007 | -14.7 | 18.6 | 11 |
| GBPUSD | TRAIN | 143 | 36 | 0.94 | -0.044 | +0.059 | 0.713 | -1.6 | 4.7 | 7 |
| GBPUSD | VALID | 72 | 18 | 0.35 | -0.615 | -0.511 | 0.000 | -10.5 | 11.1 | 11 |
| GBPUSD | OOS | 66 | 32 | 0.76 | -0.186 | -0.058 | 0.306 | -3.1 | 4.8 | 9 |
| USDJPY | ALL | 246 | 30 | 0.78 | -0.165 | -0.107 | 0.073 | -9.8 | 14.2 | 16 |
| USDJPY | TRAIN | 120 | 36 | 1.04 | +0.029 | +0.077 | 0.824 | +0.8 | 2.8 | 10 |
| USDJPY | VALID | 66 | 20 | 0.41 | -0.553 | -0.496 | 0.002 | -8.8 | 9.6 | 16 |
| USDJPY | OOS | 60 | 32 | 0.83 | -0.126 | -0.048 | 0.492 | -1.9 | 3.8 | 9 |
| XAUUSD | ALL | 191 | 39 | 1.21 | +0.131 | +0.154 | 0.220 | +6.3 | 4.2 | 10 |
| XAUUSD | TRAIN | 104 | 37 | 1.10 | +0.065 | +0.092 | 0.651 | +1.6 | 4.2 | 10 |
| XAUUSD | VALID | 38 | 42 | 1.40 | +0.236 | +0.252 | 0.340 | +2.2 | 1.0 | 4 |
| XAUUSD | OOS | 49 | 41 | 1.31 | +0.192 | +0.211 | 0.384 | +2.3 | 1.9 | 6 |
| US30 | ALL | 84 | 30 | 0.83 | -0.127 | -0.108 | 0.419 | -2.7 | 3.8 | 9 |
| US30 | TRAIN | 37 | 30 | 0.80 | -0.149 | -0.128 | 0.524 | -1.4 | 2.5 | 9 |
| US30 | VALID | 26 | 31 | 0.94 | -0.043 | -0.028 | 0.885 | -0.3 | 1.3 | 5 |
| US30 | OOS | 21 | 29 | 0.75 | -0.189 | -0.172 | 0.548 | -1.0 | 2.3 | 9 |
| NAS100 | ALL | 72 | 36 | 1.06 | +0.048 | +0.061 | 0.846 | +0.8 | 3.6 | 9 |
| NAS100 | TRAIN | 39 | 36 | 1.28 | +0.213 | +0.226 | 0.587 | +2.0 | 2.5 | 8 |
| NAS100 | VALID | 16 | 50 | 1.44 | +0.294 | +0.306 | 0.502 | +1.2 | 1.0 | 2 |
| NAS100 | OOS | 17 | 24 | 0.46 | -0.560 | -0.547 | 0.157 | -2.4 | 3.3 | 9 |
| US500 | ALL | 85 | 39 | 1.13 | +0.089 | +0.107 | 0.630 | +1.8 | 4.3 | 7 |
| US500 | TRAIN | 39 | 44 | 1.55 | +0.334 | +0.353 | 0.265 | +3.3 | 2.1 | 5 |
| US500 | VALID | 26 | 35 | 0.91 | -0.060 | -0.043 | 0.830 | -0.4 | 2.0 | 7 |
| US500 | OOS | 20 | 35 | 0.78 | -0.196 | -0.178 | 0.615 | -1.0 | 2.5 | 5 |
| BTCUSD | ALL | 266 | 33 | 0.86 | -0.101 | +0.009 | 0.253 | -6.6 | 9.2 | 11 |
| BTCUSD | TRAIN | 133 | 36 | 0.97 | -0.023 | +0.091 | 0.857 | -0.8 | 5.5 | 11 |
| BTCUSD | VALID | 64 | 33 | 0.85 | -0.110 | -0.003 | 0.543 | -1.8 | 3.2 | 7 |
| BTCUSD | OOS | 69 | 29 | 0.69 | -0.242 | -0.137 | 0.146 | -4.1 | 4.5 | 6 |

## Xulosa

**Xulosa:** umumiy natija salbiy. Faqat XAUUSD uchala davrda musbat (PF 1.21), lekin statistik ahamiyatsiz (p=0.22). **Holat: WATCHLIST (XAUUSD)**. MT5 real-tick testida qayta tekshiriladi; demo uchun tavsiya etilmaydi.
