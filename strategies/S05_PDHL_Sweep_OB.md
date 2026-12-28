# S05 — Top-down: PDH/PDL sweep → order block

*Hujjat sanasi: 2026-12-27 · versiya 0.1*

**Manba:** rrracademy.uz, reel DhXUffEKNvP. D1 PDH/PDL → H4 diapazon → M15 order block, stop OB ostida. TP berilmagan.
**Toifa:** SMC / Intraday / Reversal. **TF:** H1 (M15 tarixi bu ma'lumotda yo'q; MT5'da M15 da qayta sinaladi).

**Qoidalar**
- H1 sham low < oldingi kun low (PDL) va close > PDL → sweep (long). Short PDH'da teskari.
- Keyingi 7 sham ichida close > oxirgi 5 sham high → BOS.
- Order block = BOS'dan oldingi oxirgi bearish sham. Limit entry = OB high. SL = OB low − 10% OB. TP = 2R. 8 sham amal qiladi. 20:00 UTC da yopish. Kuniga 1 savdo.

## Backtest (Python, mustaqil tekshiruv)

**Ma'lumot:** Yahoo Finance H1, taxminan 2 yil (2024-03 → 2026-12). XAUUSD = COMEX GC=F fyuchers; US30/NAS100/US500 = naqd indekslar, faqat birja soatlari. Bu broker CFD narxlari EMAS. MT5 real-tick testi hali o'tkazilmagan.
**Xarajat:** har savdoda round-trip spread+komissiya+slippage, narxga proporsional (EURUSD 1.5 pip, XAU 0.45$, BTC 40$ ekvivalenti); cost > risk/3 bo'lgan savdo o'tkazib yuboriladi.
**Bo'linish:** TRAIN 50% / VALID 25% / OOS 25% (vaqt bo'yicha). Parametrlar OLDINDAN belgilangan, ma'lumotga moslashtirilmagan.
**R** = boshlang'ich risk birligi. Net % 0.25% risk/savdo bilan murakkab foizda.

| Instrument | Davr | Savdolar | Win% | PF | Exp R (net) | Exp R (gross) | p | Net % | MaxDD % | Ket-ket zarar |
|---|---|---|---|---|---|---|---|---|---|---|
| EURUSD | ALL | 126 | 33 | 0.64 | -0.262 | -0.114 | 0.020 | -8.0 | 9.7 | 7 |
| EURUSD | TRAIN | 60 | 37 | 0.75 | -0.162 | -0.023 | 0.326 | -2.4 | 4.2 | 6 |
| EURUSD | VALID | 43 | 33 | 0.67 | -0.245 | -0.096 | 0.220 | -2.6 | 4.2 | 6 |
| EURUSD | OOS | 23 | 22 | 0.37 | -0.554 | -0.385 | 0.030 | -3.1 | 3.2 | 7 |
| GBPUSD | ALL | 137 | 30 | 0.63 | -0.250 | -0.080 | 0.017 | -8.3 | 8.6 | 9 |
| GBPUSD | TRAIN | 63 | 30 | 0.62 | -0.262 | -0.091 | 0.099 | -4.1 | 4.3 | 8 |
| GBPUSD | VALID | 39 | 33 | 0.89 | -0.072 | +0.097 | 0.739 | -0.7 | 2.7 | 6 |
| GBPUSD | OOS | 35 | 26 | 0.38 | -0.429 | -0.258 | 0.015 | -3.7 | 3.9 | 8 |
| USDJPY | ALL | 166 | 45 | 1.10 | +0.053 | +0.154 | 0.597 | +2.1 | 4.1 | 10 |
| USDJPY | TRAIN | 90 | 44 | 1.17 | +0.096 | +0.181 | 0.503 | +2.1 | 3.6 | 5 |
| USDJPY | VALID | 35 | 40 | 1.06 | +0.031 | +0.130 | 0.885 | +0.3 | 2.2 | 10 |
| USDJPY | OOS | 41 | 49 | 0.95 | -0.023 | +0.117 | 0.898 | -0.3 | 2.1 | 3 |
| XAUUSD | ALL | 131 | 37 | 0.90 | -0.053 | -0.011 | 0.612 | -1.8 | 3.4 | 13 |
| XAUUSD | TRAIN | 62 | 40 | 1.06 | +0.029 | +0.085 | 0.854 | +0.4 | 1.3 | 4 |
| XAUUSD | VALID | 35 | 37 | 1.16 | +0.088 | +0.117 | 0.699 | +0.8 | 1.7 | 4 |
| XAUUSD | OOS | 34 | 29 | 0.40 | -0.348 | -0.318 | 0.026 | -2.9 | 3.1 | 13 |
| US30 | ALL | 51 | 41 | 1.09 | +0.036 | +0.068 | 0.818 | +0.4 | 1.9 | 6 |
| US30 | TRAIN | 29 | 34 | 0.85 | -0.074 | -0.037 | 0.726 | -0.5 | 1.5 | 6 |
| US30 | VALID | 13 | 38 | 0.65 | -0.132 | -0.104 | 0.585 | -0.4 | 0.5 | 3 |
| US30 | OOS | 9 | 67 | 3.43 | +0.630 | +0.657 | 0.160 | +1.4 | 0.3 | 1 |
| NAS100 | ALL | 49 | 37 | 1.09 | +0.056 | +0.088 | 0.824 | +0.6 | 1.9 | 6 |
| NAS100 | TRAIN | 27 | 41 | 1.29 | +0.144 | +0.172 | 0.679 | +1.0 | 1.2 | 4 |
| NAS100 | VALID | 15 | 27 | 0.94 | -0.047 | -0.009 | 0.923 | -0.2 | 1.7 | 6 |
| NAS100 | OOS | 7 | 43 | 0.92 | -0.059 | -0.029 | 0.928 | -0.1 | 0.7 | 2 |
| US500 | ALL | 64 | 45 | 1.08 | +0.038 | +0.077 | 0.796 | +0.6 | 2.7 | 6 |
| US500 | TRAIN | 31 | 48 | 1.28 | +0.122 | +0.159 | 0.579 | +0.9 | 1.7 | 6 |
| US500 | VALID | 17 | 47 | 0.84 | -0.087 | -0.036 | 0.764 | -0.4 | 1.0 | 4 |
| US500 | OOS | 16 | 38 | 1.02 | +0.009 | +0.040 | 0.976 | +0.0 | 0.6 | 3 |
| BTCUSD | ALL | 107 | 39 | 0.71 | -0.170 | -0.020 | 0.130 | -4.5 | 4.6 | 11 |
| BTCUSD | TRAIN | 54 | 31 | 0.56 | -0.296 | -0.137 | 0.066 | -3.9 | 4.5 | 11 |
| BTCUSD | VALID | 34 | 47 | 0.91 | -0.043 | +0.091 | 0.827 | -0.4 | 2.0 | 4 |
| BTCUSD | OOS | 19 | 47 | 0.92 | -0.040 | +0.113 | 0.886 | -0.2 | 0.9 | 3 |

## Xulosa

**Xulosa:** EURUSD va GBPUSD'da statistik ahamiyatli salbiy (p≈0.02). USDJPY va indekslarda ≈0. **Holat: REJECTED (H1 talqini).** M15 versiyasi MT5'da sinalishi kerak, chunki asl qoida M15.
