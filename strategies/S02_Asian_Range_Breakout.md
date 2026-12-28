# S02 — Osiyo diapazoni breakout (London ochilishi)

*Hujjat sanasi: 2026-12-27 · versiya 0.1*

**Manba:** Instagram'dan emas. Bu klassik sessiya-breakout (umumiy adabiyot) bo'lib, taqqoslash uchun benchmark sifatida olindi. EA: `expert_advisors/TAI_S02_AsianBreakout_v0.1.mq5`.
**Toifa:** Breakout / Intraday. **TF:** M15 (EA), H1 (Python testi). **Instrumentlar:** FX, XAU, BTC. Indekslar chiqarildi: naqd indeks ma'lumotida Osiyo sessiyasi yo'q.

**Qoidalar**
- Diapazon: 00:00–07:00 UTC (= 05:00–12:00 Toshkent, = 02:00–09:00 MetaQuotes-Demo server vaqti, qishda UTC+2).
- Filtr: diapazon balandligi kechagi D1 ATR(14) ning 0.15–0.60 qismi bo'lishi kerak.
- Entry: 07:00–11:00 UTC oralig'ida yopilgan sham close > high + 0.1×ATR → BUY; close < low − 0.1×ATR → SELL.
- SL = diapazonning qarama-qarshi tomoni. TP = 1.5R. 20:00 UTC da majburiy yopish. Kuniga 1 savdo.

## Backtest (Python, mustaqil tekshiruv)

**Ma'lumot:** Yahoo Finance H1, taxminan 2 yil (2024-03 → 2026-12). XAUUSD = COMEX GC=F fyuchers; US30/NAS100/US500 = naqd indekslar, faqat birja soatlari. Bu broker CFD narxlari EMAS. MT5 real-tick testi hali o'tkazilmagan.
**Xarajat:** har savdoda round-trip spread+komissiya+slippage, narxga proporsional (EURUSD 1.5 pip, XAU 0.45$, BTC 40$ ekvivalenti); cost > risk/3 bo'lgan savdo o'tkazib yuboriladi.
**Bo'linish:** TRAIN 50% / VALID 25% / OOS 25% (vaqt bo'yicha). Parametrlar OLDINDAN belgilangan, ma'lumotga moslashtirilmagan.
**R** = boshlang'ich risk birligi. Net % 0.25% risk/savdo bilan murakkab foizda.

| Instrument | Davr | Savdolar | Win% | PF | Exp R (net) | Exp R (gross) | p | Net % | MaxDD % | Ket-ket zarar |
|---|---|---|---|---|---|---|---|---|---|---|
| EURUSD | ALL | 450 | 47 | 1.00 | +0.002 | +0.067 | 0.971 | +0.1 | 4.9 | 8 |
| EURUSD | TRAIN | 218 | 47 | 1.01 | +0.004 | +0.067 | 0.957 | +0.1 | 2.5 | 5 |
| EURUSD | VALID | 116 | 47 | 0.95 | -0.022 | +0.042 | 0.812 | -0.7 | 4.1 | 8 |
| EURUSD | OOS | 116 | 47 | 1.05 | +0.022 | +0.092 | 0.804 | +0.6 | 2.6 | 6 |
| GBPUSD | ALL | 465 | 46 | 0.97 | -0.015 | +0.061 | 0.757 | -1.9 | 4.2 | 8 |
| GBPUSD | TRAIN | 231 | 45 | 0.97 | -0.016 | +0.058 | 0.817 | -1.0 | 4.2 | 8 |
| GBPUSD | VALID | 119 | 45 | 0.88 | -0.057 | +0.010 | 0.537 | -1.7 | 3.5 | 5 |
| GBPUSD | OOS | 115 | 50 | 1.07 | +0.031 | +0.119 | 0.745 | +0.9 | 2.1 | 5 |
| USDJPY | ALL | 268 | 48 | 1.07 | +0.023 | +0.063 | 0.634 | +1.5 | 2.0 | 6 |
| USDJPY | TRAIN | 118 | 52 | 1.23 | +0.066 | +0.097 | 0.367 | +1.9 | 1.1 | 4 |
| USDJPY | VALID | 74 | 45 | 0.90 | -0.036 | -0.001 | 0.711 | -0.7 | 2.0 | 4 |
| USDJPY | OOS | 76 | 46 | 1.05 | +0.015 | +0.073 | 0.871 | +0.3 | 1.5 | 6 |
| XAUUSD | ALL | 191 | 46 | 0.88 | -0.049 | -0.031 | 0.450 | -2.4 | 6.3 | 8 |
| XAUUSD | TRAIN | 111 | 39 | 0.72 | -0.133 | -0.113 | 0.133 | -3.6 | 4.6 | 8 |
| XAUUSD | VALID | 33 | 42 | 0.67 | -0.167 | -0.148 | 0.317 | -1.4 | 2.4 | 5 |
| XAUUSD | OOS | 47 | 64 | 2.22 | +0.233 | +0.244 | 0.030 | +2.8 | 0.7 | 3 |
| BTCUSD | ALL | 257 | 43 | 0.76 | -0.107 | -0.041 | 0.056 | -6.7 | 9.4 | 10 |
| BTCUSD | TRAIN | 129 | 41 | 0.71 | -0.137 | -0.066 | 0.083 | -4.4 | 5.3 | 10 |
| BTCUSD | VALID | 69 | 36 | 0.53 | -0.247 | -0.181 | 0.025 | -4.2 | 4.2 | 9 |
| BTCUSD | OOS | 59 | 54 | 1.39 | +0.121 | +0.180 | 0.300 | +1.8 | 1.1 | 4 |

## Xulosa

**Xulosa:** FX'da gross expectancy +0.06…+0.12R, lekin xarajatdan keyin ≈0. Ya'ni edge spreaddan kichik. XAU OOS yaxshi (p=0.03), ammo TRAIN/VALID salbiy, demak barqaror emas. **Holat: NO EDGE.** EA faqat MT5 Tester infratuzilmasini sinash va real spread bilan solishtirish uchun saqlanadi.
