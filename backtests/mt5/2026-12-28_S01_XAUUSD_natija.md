# S01 EMA/RSI pullback v0.1 — XAUUSD H1, MT5 Strategy Tester (2026-12-28)

## Sozlama (oldindan belgilangan, optimizatsiyasiz)
| | |
|---|---|
| EA | `expert_advisors/TAI_S01_EmaRsiPullback_v0.1.mq5` (default inputs, risk 0.25%) |
| Broker / server | MetaQuotes Ltd. / MetaQuotes-Demo (demo), hedging |
| Davr | 2023.01.01 – 2026.12.26, H1 |
| Model | **1 minute OHLC** (`Model=1`) — real ticks EMAS (sabab pastda) |
| Depozit | 10 000 USD, 1:100 |
| Spread | tarixiy bar spreadi (XAUUSD odatda 12–15 pt = 0.12–0.15 USD) |
| Komissiya | 0 (MetaQuotes-Demo XAUUSD) ; swap: long −12.60, short −4.60 (hisobda) |
| Konfiguratsiya | `backtests/mt5/configs/S01_XAUUSD_H1_2023_2026_M1OHLC.ini` |
| History quality | 98%, 23 367 bar, 5 589 405 generatsiya qilingan tick |

**Nega real ticks emas:** `Model=4` bilan run boshlandi, lekin MetaQuotes-Demo serveridan XAUUSD real-tick tarixini yuklash
~11 daqiqada 8% ga yetdi (to'liq yuklash ~2 soat+). Run to'xtatildi va 1-minute OHLC bilan bajarildi.
`backtests/mt5/configs/S01_XAUUSD_H1_2023_2026_realticks.ini` keyingi tunda ishga tushirish uchun tayyor.
**ACCEPTANCE_CRITERIA 1-band (real ticks) shuning uchun hali bajarilmagan.**

## MT5 hisoboti (asosiy qatorlar)
Sof foyda +682.74 USD · PF 1.17 · savdolar 293 (long 178 / short 115) · win 38.23% ·
o'rtacha yutuq 41.65 / zarar −22.00 · max equity DD 3.04% (314.74) · recovery 2.17 · Sharpe 1.80 · Z-score 1.63 ·
ketma-ket zararlar max 10.

## Mustaqil qayta hisoblash (`tools/mt5_deals_stats.js`, deals jadvalidan)
MT5 bilan **mos keldi**: 293 savdo, net +682.74, PF 1.17.

| Bo'lim | Savdo | Win | PF | Expectancy (R) | Bootstrap 95% CI | p (bir tomonlama) | Net USD | Swap |
|---|---|---|---|---|---|---|---|---|
| ALL | 293 | 38.2% | 1.17 | +0.092 | [−0.040, +0.235] | 0.097 | +682.74 | −35.03 |
| TRAIN 2023–2024 | 182 | 37.4% | 1.14 | +0.077 | [−0.104, +0.255] | 0.20 | +348.30 | −27.29 |
| VALID 2025 | 71 | 42.3% | 1.36 | +0.162 | [−0.093, +0.416] | 0.11 | +299.78 | −6.60 |
| OOS 2026 | 40 | 35.0% | 1.06 | +0.034 | [−0.342, +0.428] | 0.43 | +34.66 | −1.14 |
| faqat long | 178 | 41.6% | 1.34 | +0.171 | [−0.005, +0.370] | 0.030 | +772.10 | |
| faqat short | 115 | 33.0% | 0.95 | −0.031 | [−0.245, +0.168] | 0.61 | −89.36 | |

Chiqishlar: TP 112, SL 180, boshqa 1. 5 ta signal "Market closed" (23:00 server) sabab bajarilmadi.

*2026-12-28 tuzatish: bootstrap CI'lar RNG bug tuzatilgandan keyin qayta hisoblandi; long/short qatorlaridagi CI eski hisobdan, xulosa o'zgarmaydi.*

## Qabul mezonlari bo'yicha xulosa
| Mezon | Natija |
|---|---|
| 1. Real ticks | ❌ (M1 OHLC) |
| 2. TRAIN ≥100, OOS ≥30 | ✅ 182 / 40 |
| 3. Har bo'limda > +0.10R | ❌ TRAIN 0.077, OOS 0.034 |
| 4. PF ≥ 1.3, p < 0.05, CI quyi > 0 | ❌ PF 1.17, p 0.097, CI quyi −0.040 |
| 5. Max DD ≤ 10% | ✅ 3.04% |

**XULOSA: S01 v0.1 qabul mezonlaridan O'TMADI.** "Faqat long" varianti yaxshiroq ko'rinadi (p 0.03),
lekin bu natijani ko'rgandan keyin tanlash — data snooping; uni yangi gipoteza sifatida faqat yangi
(hali ko'rilmagan) ma'lumotda tekshirish mumkin.

## Kichik hisob uchun muhim topilma
Tester jurnalidagi har bir kirishdagi 0.01 lot xavfi (SL masofasi × 1 USD/pt):

| Yil | Savdo | 0.01 lot xavfi (median) | ≤ 7.5 USD (3000×0.25%) | ≤ 15 USD (3000×0.5%) |
|---|---|---|---|---|
| 2023 | 92 | 6.46 | 69 | 92 |
| 2024 | 90 | 8.41 | 39 | 86 |
| 2025 | 71 | 14.66 | 2 | 39 |
| 2026 | 40 | **24.33** | **0** | **0** |

Oltin narxi va ATR o'sgani uchun 2026'da eng kichik lot (0.01) ham 3 000 USD hisobda 0.5% qattiq
chegaradan katta xavf beradi → EA risk qoidasi bo'yicha **har bir signalni SKIP_LOT bilan o'tkazib yuboradi**.
0.25% risk bilan 0.01 lot ochish uchun taxminan ≥ 9 700 USD, 0.5% bilan ≥ 4 900 USD balans kerak.
