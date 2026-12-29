# Institutional Liquidity (sweep, MSS, FVG/OB, M5): 8 shartli sinov, 2026-12-29

**Natija: 1/8. Strategiya rad etildi.** Jonli tizimga ulanmagan, order ochilmagan.

## Qoida (commit `9bf3d25`, MT5 tarixidagi birinchi sinovdan oldin yozilgan, keyin o'zgartirilmagan)
Kod: `aurelia/research/ict.mjs`. BUY va SELL bir xil qoida: teskari narxlarda 360 signal, 0 farq. Kelajakdagi shamlar ishlatilmaydi (360 tekshiruv).

1. Likvidlik: Asian High/Low, kechagi High/Low, teng tepa va pastlar (M15, 0.1 ATR ichida).
2. Sweep: M5 sham darajani teshadi va 3 sham ichida qaytib yopiladi.
3. MSS: 2 soat ichida M5 tuzilishi teskari tomonga buziladi (CHOCH yoki BOS).
4. Displacement (tanasi kamida 1 yoki 1.5 ATR) va FVG.
5. Kirish: FVG o'rtasida yoki order blockda limit order, 2 soat amal qiladi.
6. SL sweep chekkasidan 0.15 ATR narida, TP 1.5R / 2R / 3R.
7. London 09:00–13:00 yoki New York 15:00–19:00 (server vaqti).
8. 48 to'plam, tanlov faqat TRAIN da.

Muhrlashdan oldin bitta tuzatish kiritilgan: birinchi nusxa setupni juda erta bekor qilardi. O'shanda faqat setuplar soni ko'rilgan, foyda yoki zarar emas.

**Cheklov:** narx va tik soni kim savdo qilayotganini ko'rsatmaydi. "Institutional" bu yerda faqat tez, bir tomonlama, FVG qoldirgan harakat degani. Hajm = tiklar soni, haqiqiy birja hajmi emas.

## Ma'lumot va xarajat
MT5 (MetaQuotes-Demo) XAUUSD, 2023-06-01 … 2026-12-25, 1 252 578 daqiqa. **Real tiklar faqat 2025-12-01 dan** (OOS davri), undan oldin MT5 M1 shamlari. OOS real tiklardan yig'ilgan daqiqalik bid va ask chekkalarida hisoblangan, MT5 testerida tikma-tik o'ynatilmagan.
Broker spredi, slippage 0.05 $ SL da (kirish limit order, unda slippage yo'q), komissiya 0.06 $/oz (demoda aslida 0).

## Imkoniyatlar soni (3.57 yil)
1954 sweep → 631 MSS → 337 displacement + FVG → 105 signalga hamma agent rozi → 62 savdo. Qolgan 43 signalda savdo bo'lmagan: limit narxi to'lmagan yoki oldingi order/pozitsiya band bo'lgan.
Haftasiga 0.57 signal va 0.34 savdo. Real tik davrida 24 signal, 12 savdo.

## Tanlangan to'plam: FVG o'rtasi, displacement 1 ATR, H1 trend so'ralmaydi, momentum va hajm so'raladi, 3R; 0.01 lot

| Davr | Tomon | Savdo | Foydali | Zararli | Yutuq | PF (R) | O'rtacha | Sof | Pasayish |
|---|---|---|---|---|---|---|---|---|---|
| TRAIN 2023-06…2025-02 | jami | 43 | 12 | 31 | 27.9% | 0.79 | -0.153R | -4 $ | 40 $ |
| | BUY | 14 | 4 | 10 | 28.6% | 1.01 | +0.010R | -3 $ | 13 $ |
| | SELL | 29 | 8 | 21 | 27.6% | 0.70 | -0.231R | -1 $ | 34 $ |
| VALID 2025-03…2025-11 | jami | 7 | 1 | 6 | 14.3% | 0.25 | -0.658R | -24 $ | 37 $ |
| | BUY | 4 | 1 | 3 | 25.0% | 0.50 | -0.384R | -8 $ | 21 $ |
| | SELL | 3 | 0 | 3 | 0% | 0.00 | -1.023R | -16 $ | 16 $ |
| OOS, real tik 2025-12…2026-12 | jami | 12 | 7 | 5 | 58.3% | 2.86 | +0.780R | +195 $ | 80 $ |
| | BUY | 8 | 4 | 4 | 50.0% | 1.75 | +0.380R | +118 $ | 58 $ |
| | SELL | 4 | 3 | 1 | 75.0% | 7.29 | +1.580R | +77 $ | 22 $ |
| Hammasi | jami | 62 | 20 | 42 | 32.3% | 0.96 | -0.029R | +168 $ | 80 $ |
| | BUY | 26 | 9 | 17 | 34.6% | 1.10 | +0.063R | +107 $ | 58 $ |
| | SELL | 36 | 11 | 25 | 30.6% | 0.87 | -0.096R | +61 $ | 34 $ |

- OOS yaxshi ko'rinadi, lekin 12 savdo dalil uchun kam (kamida 30 kerak). O'rtachaning 95% oralig'i -0.52R … +2.00R.
- Jami +168 $ ning hammasi OOS dan; undan oldin -28 $. Riskka nisbatan jami -1.8R.
- Walk-forward: 52 savdo, PF 0.65, -13.5R, 11 oynadan 3 tasi foydada, bittasi nolda.
- Parametrlar: 48 to'plamdan 3 tasi barqaror. TRAIN da 7 tasi, VALID da 13 tasi foydada.
- Monte Carlo: butun davrda zarar ehtimoli 59%; OOS da savdo kamligi uchun hisoblanmaydi, shart o'tmagan deb olingan.
- 2x xarajat: hammasi PF 0.87.
- Eng ko'p savdo bergan to'plam (momentum va hajm so'ralmaydi, 1.5R): 112 savdo, jami PF 0.87.
- OOS davri oldingi strategiyalarda ham ko'p marta ko'rilgan, shuning uchun u to'liq yangi dalil emas.

## 9 agent
Har biri setupga alohida hisob bilan ha yoki yo'q deydi (hisoblash moduli, sun'iy intellekt emas). 337 to'liq setupdan rad etgani (bitta setupni bir nechta agent rad etishi mumkin):

| Agent | Rad etgan |
|---|---|
| Volume Analyst | 171 |
| Session Analyst | 152 |
| Momentum Analyst | 7 |
| Entry Confirmation Analyst | 2 |
| Market Structure Analyst | 0 (tanlangan to'plamda H1 trend so'ralmaydi) |
| Liquidity, Institutional Behavior | 0 (setupning o'zi ularning shartidan tuzilgan) |
| Independent Reviewer | 0 (setupni shamlardan qayta hisoblaydi, xato topmagan) |
| Risk Manager | pastdagi jadval |

## Risk Manager (2957 $, 0.5%, bitta pozitsiya, kunlik -15 $ / +40 $, ketma-ket 2 zarardan keyin to'xtash)

| Davr | Savdo | Foydali | Sof | Pasayish | 0.01 lot ham riskdan katta |
|---|---|---|---|---|---|
| OOS | 4 | 2 | +46 $ | 24 $ | 8 |
| Hammasi | 53 | 15 | -73 $ | 155 $ (5.2%) | 9 |

**Kunlik limit bir marta oshgan: -31.71 $.** 2024-06-12 dagi SELL da narx stopdan sakrab o'tgan, zarar rejadagidan 2.26 marta katta. Stop Loss zararni cheklaydi, lekin aynan 15 $ ni kafolatlamaydi.
