# XAU v0.2 — tadqiqot protokoli (natijalarni ko'rishdan OLDIN yozildi, 2026-12-28)

Maqsad: XAUUSD uchun 0.5% risk chegarasida, 3 000 USD demo hisobda **0.01 lot bilan bajarsa bo'ladigan**
(SL ≤ 15 USD/oz) strategiya topish yoki topilmaganini halol qayd etish.

## Ma'lumot va muhit
- MT5 Strategy Tester, MetaQuotes-Demo, XAUUSD, EA `TAI_XAU_v0.2` (M15 signal).
- Depozit **3 000 USD**, 1:100, `InpRiskPct = 0.5` (qattiq chegara bilan teng, oshirilmaydi), `InpMaxSLPrice = 15`.
- Kunlik/haftalik zarar chegarasi 1.5% / 3%. Bir vaqtda 1 pozitsiya. Time-exit 23:00 server.
- Tanlash bosqichi: `Model=1` (1 minute OHLC). Yakuniy tekshiruv: `Model=4` (real ticks).

## Bo'limlar
| | Davr | Vazifa |
|---|---|---|
| TRAIN | 2023-01-01 – 2024-12-31 | parametr optimizatsiyasi |
| VALID | 2025-01-01 – 2025-12-31 | MT5 forward (`ForwardMode=4`), faqat tanlash uchun |
| OOS | 2026-01-01 – 2026-12-26 | **bir marta**, tanlangan bitta variant uchun |

## Gipotezalar va to'r (jami 72 variant — boshqa variant sinalmaydi)
*Tuzatish (hali hech bir natija ko'rilmasdan): MT5 optimizatori faqat start/step/stop to'rini qabul qiladi,
shuning uchun dastlabki 54 variantli to'r quyidagi arifmetik to'rga almashtirildi.*
- **S1 PULLBACK**: `InpRR` 1.5..3.0 qadam 0.5 {1.5, 2, 2.5, 3} × `InpSwingBars` {3, 5, 7} × `InpPbEma` {20, 50} = 24
- **S2 LONDON_ORB**: `InpOrBars` {2, 4, 6, 8} × `InpOrSlMode` {0, 1} × `InpRR` {1, 1.5, 2} × `InpTrendFilter` {false, true} = 48
- Boshqa barcha parametrlar default. Optimizatsiyada `ExecutionMode=0`; yakuniy testlarda tasodifiy kechikish (`-1`).

## Tanlash qoidasi
1. TRAIN: savdolar ≥ 100 bo'lgan variantlar orasidan Custom (PF·√n/(1+DD%)) bo'yicha har strategiyadan eng yaxshi 3 tasi.
2. Ulardan VALID'da PF ≥ 1.2 va savdolar ≥ 30 bo'lganlari ichida VALID expectancy (Expected Payoff) eng yuqorisi → **1 ta finalist**.
3. Hech biri 2-bandga mos kelmasa → "strategiya topilmadi", OOS ishlatilmaydi.
4. Finalist: OOS 2026 (M1 OHLC) + to'liq davr real ticks; spread ×1.5 sezgirlik (`InpMaxSpreadPts` emas — tester custom spread bilan) ; ±20% parametr qo'shnilari.
5. Qabul: `backtests/ACCEPTANCE_CRITERIA.md` (o'zgarmaydi). O'tmasa — EA qog'oz rejimida qoladi, avtomatik order YOQILMAYDI.
