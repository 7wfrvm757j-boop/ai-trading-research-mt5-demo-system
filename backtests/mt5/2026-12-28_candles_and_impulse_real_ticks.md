# Shamlar va impuls: MT5 haqiqiy tick tekshiruvi (0.01 lot) - hech biri o'tmadi

1. `analysis/candle_pattern_test.py` (Binance XAUUSDT, 1 yil, 7 xil sham, M5/M15): shamdan keyingi 3 shamda kutilgan tomonga yurish 42-55%, ko'pi 47-50%. Eng yaxshi nomzod: M5 engulfing trend tomonga (EMA50/200), 2R: +161 / +538 / +245 USD, t=1.7, eng katta pasayish 497 USD.
2. Shu qoida MT5 haqiqiy tickda (TAI_XAU_Lab mode 16, 01-24 server):

| TP | 2025-12...2026-04 | 2026-05...08 | 2026-09...12-27 | Jami |
|---|---|---|---|---|
| 1R | +94.07 | +4.08 | -264.69 | -166.54 |
| 1.5R | +254.60 | -40.01 | -294.82 | -80.23 |
| 2R | +70.61 | +41.27 | -478.39 | -366.51 |

Ochiq narxdagi natija brokerning tick narxida takrorlanmadi.

3. Impuls qoidasi (mode 13-15, 0.01 lot, TP 3/5, SL 3/6), 2026-09...12-27, 03-21 server: 12 variant, -255.87 ... +14.66, faqat 2 tasi musbat (+14.66, +8.01).
4. Tungi 01-04 server: mode 15, TP 5: +46.56 / +46.60 (2026-09...12), lekin 2026-05...08 da -162.65 / -198.92 va 2025-12...2026-04 da -183.36 / -136.41.

Demo robot o'zgartirilmadi (NY + PDHL).
