# Yolg'on teshilish (False Breakout, M5): 8 shartli sinov, 2026-12-29

**Natija: 0/8. Strategiya rad etildi.** Jonli tizimga ulanmagan, order ochilmagan.

## Qoida (birinchi sinovdan oldin yozilgan, commit `73f68b3`, keyin o'zgartirilmagan)
Kod: `aurelia/research/false_break.mjs`. BUY va SELL bir xil qoida (teskari narxlarda 8901 signal, 0 farq), kelajakdagi shamlar ishlatilmaydi.

- Daraja: oldingi N ta M5 shamning tepasi (yoki pasti), kamida 3 sham oldingi.
- Sham darajani teshadi va 3 sham ichida birinchi marta qaytib yopiladi. Teshish chuqurligi 0.1 ATR(M5) dan 1 ATR(M15) gacha.
- Tanlov: yopilish oraliqning chekka uchdan birida; H1 tuzilishi savdo tomonda.
- Kirish bozor narxida, SL chekkadan 0.15 ATR(M5) narida, TP 1R / 2R / 3R. Spred ≤ 0.50 $, 03:00–21:00 server.
- 36 to'plam (N 24/48/96), tanlov faqat TRAIN da. Egasining 3622 misoli qoida yozilayotganda ma'lum edi, shuning uchun u dalil emas.

## Ma'lumot
MT5 (MetaQuotes-Demo) XAUUSD, 2023-06-01 … 2026-12-25 (3.57 yil), 1 252 578 daqiqa.
**Real tiklar brokerda faqat 2025-12-01 dan bor**, ya'ni OOS davri. Undan oldin MT5 M1 shamlari. OOS har daqiqaning real tiklardan olingan bid va ask chekkalarida hisoblangan; MT5 testerida tikma-tik qayta o'ynatilmagan, chunki buning uchun jonli MT5 ni yopish kerak edi.
Xarajat: broker spredi (OOS o'rtacha 0.199 $), slippage 0.05 $ kirishda va SL da, komissiya 0.06 $/oz (demo hisobda aslida 0).

## Tanlangan to'plam: N=48 (4 soat), chekka uchdan bir, H1 trend, 2R; 0.01 lot

| Davr | Tomon | Savdo | Yutuq | PF (R) | O'rtacha | Sof | Pasayish |
|---|---|---|---|---|---|---|---|
| TRAIN 2023-06…2025-02 | jami | 539 | 33.2% | 0.86 | -0.097R | -88 $ | 136 $ |
| | BUY | 288 | 34.7% | 0.92 | -0.054R | -49 $ | 81 $ |
| | SELL | 251 | 31.5% | 0.80 | -0.146R | -39 $ | 90 $ |
| VALID 2025-03…2025-11 | jami | 228 | 32.9% | 0.92 | -0.057R | -5 $ | 165 $ |
| | BUY | 140 | 35.0% | 1.02 | +0.013R | +8 $ | 108 $ |
| | SELL | 88 | 29.5% | 0.78 | -0.168R | -13 $ | 78 $ |
| OOS 2025-12…2026-12 | jami | 284 | 33.1% | 0.90 | -0.065R | -78 $ | 314 $ |
| | BUY | 163 | 33.1% | 0.88 | -0.079R | +8 $ | 231 $ |
| | SELL | 121 | 33.1% | 0.93 | -0.047R | -86 $ | 211 $ |
| Hammasi | jami | 1051 | 33.1% | 0.89 | -0.080R | -170 $ | 314 $ |

- Walk-forward: 870 savdo, PF 0.84, -303 $, 11 oynadan 3 tasi foydada.
- Parametrlar: 36 to'plamdan TRAIN da 0 tasi, VALID da 0 tasi foydada.
- Monte Carlo (0.5% risk): zarar ehtimoli 85%, 20% dan katta pasayish ehtimoli 66%.
- 2x xarajat OOS: PF 0.85. Slippage va komissiyasiz OOS ham zararda: PF 0.94.

## 2026-12-29 misoli (nazariy, 0.01 lot, Toshkent vaqti)

| Vaqt | Teshilgan daraja | Entry | SL | TP | Natija |
|---|---|---|---|---|---|
| 06:10 | 3608.82 | 3604.12 | 3614.41 | 3583.53 | -10.45 $ |
| 06:35 | 3613.75 | 3611.77 | 3615.53 | 3604.25 | +7.41 $ |
| 12:20 | 3619.42 | 3617.93 | 3620.39 | 3613.01 | -2.62 $ |
| 13:25 | 3621.37 | 3619.92 | 3622.56 | 3614.63 | -2.80 $ |
| 13:45 | 3622.06 | 3621.32 | 3624.59 | 3614.78 | +6.43 $ |

Beshtasi ham SELL, jami -2.03 $.
