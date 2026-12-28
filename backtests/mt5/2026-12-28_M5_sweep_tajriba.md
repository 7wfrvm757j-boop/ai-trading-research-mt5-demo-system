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

## v0.2 (2026-12-28, foydalanuvchi so'rovi: 0.05–0.10 lot, 10–20 USD da yopish)
MT5 optimizatsiya, 800 variant, M1 OHLC (real tick EMAS), TRAIN 2026-06-01…11-30, FORWARD 2026-12-01…12-27.
Lookback 6, RR 3, 24 bar, breakeven yoqilgan, risk chegarasi testda 1.2%:

| Yopish (USD) | Trend filtri | TRAIN savdo | TRAIN foyda | PF | DD % | Dekabr |
|---|---|---|---|---|---|---|
| 0 (o'chiq) | ha | 177 | +306.83 | 1.14 | 12.1 | tekshirilmagan |
| 10 | ha | 196 | +392.00 | 1.25 | 6.1 | tekshirilmagan |
| **15 (tanlandi)** | ha | 206 | +558.09 | 1.27 | 5.5 | tekshirilmagan |
| 20 | ha | 205 | +505.91 | 1.21 | 5.6 | tekshirilmagan |
| 10 | yo'q | 934 | +2015.09 | 1.26 | 10.2 | −197.32 |
| 15 | yo'q | 880 | +1244.42 | 1.13 | 12.3 | −123.63 |
| 20 | yo'q | 856 | +1286.52 | 1.12 | 12.0 | −296.62 |

- MT5 forward'ni faqat eng yaxshi variantlar uchun hisobladi; tanlangan variantning dekabr natijasi YO'Q.
- M1 OHLC modelida kichik foydada yopish natijasi oshib ko'rinishi mumkin (narx sakrab o'tadi). Real tick testi kerak.
- Demo'da ishga tushirildi 15:45 server (18:45 Toshkent): risk ≤25 USD (0.84%), kunlik zarar limiti 3%, kuniga ≤10 savdo. Qabul mezonidan o'tmagan tajriba.
