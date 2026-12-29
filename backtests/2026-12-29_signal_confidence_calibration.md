# Signal ishonchliligi foizi: kalibrlash va 8 shartli sinov, 2026-12-29

**Natija: 80% chegarasi isbotlanmadi, tavsiya qilinmaydi.** "80%" degan signal tarixda 48% yutgan, "100%" ham 48.5%. Tasodifiy tomon tanlash 47.8% bergan. Jonli robotga hech narsa ulanmagan, order ochilmagan.

## Usul (commit `73ffd8d`, birinchi natijadan oldin yozilgan, keyin o'zgartirilmagan)
Kod: `aurelia/research/votes.mjs`, `conf.mjs`, `conf_detail.mjs`.

- Jonli agentlarning o'z kodi 2023-08 … 2026-12 dagi har bir yopilgan M5 shamda (03:00–21:00 server) ishlatildi: 189 734 sham. Jonli yo'l bilan solishtirish: 100 tasodifiy paytda 800/800 ovoz bir xil. Kelajakdagi shamlar ishlatilmaydi.
- 12 agentdan 6 tasi yo'nalish beradi (Scanner, Trend, Structure, Support/Resistance, Liquidity, Momentum). Strategy Analyst faqat setup bo'lganda. Qolgan 5 tasi tekshiruvchi, BUY yoki SELL demaydi.
- **Formula A, ovozlar ulushi:** tomondagi ovozlar / berilgan ovozlar (kamida 3 ta). 80–89 = 4/5 yoki 5/6, 95–100 = hamma bir tomonda. 90–94 arifmetik jihatdan bo'lishi mumkin emas.
- **Formula B, 12 agentli ball:** rozi 1, neytral 0.5, qarshi 0; tekshiruvchilar o'tsa 1; jami / 12.
- Takrorga qarshi: bir tomonda yangi signal faqat foiz kamida 60 daqiqa chegaradan past bo'lgandan keyin.
- Savdo: bozor narxida, SL 1 yoki 2 ATR(M15), TP 1R/2R/3R; formula boshiga 12 to'plam, tanlov faqat TRAIN da. Hammasida TRAIN tanlagani: SL 2 ATR, TP 3R.
- Xarajat: broker spredi, slippage 0.05 $ kirishda va SL da, komissiya 0.06 $/oz. Real tiklar 2025-12-01 dan (OOS), undan oldin MT5 M1 shamlari. MT5 testerida tikma-tik o'ynatilmagan.
- Cheklov: yangiliklar taqvimi tarixi yo'q, News Analyst "o'tdi" deb olingan. Claude tarixda chaqirilmagan.

## 1. Kalibrlash: aytilgan foiz va haqiqiy yutish (SL = TP = 1 ATR, xarajat bilan)
Qavsda 95% oraliq (kunlar bo'yicha). Tasodifiy tomon: TRAIN 47.0%, VALID 48.3%, OOS 48.7%, hammasi 47.8%.

| Formula, guruh | TRAIN | VALID | OOS | Hammasi | BUY | SELL |
|---|---|---|---|---|---|---|
| A 60–70 | 46.7% | 49.5% | 49.0% | 48.1% [47.2–49.0] | | |
| A 70–80 | 50.2% | 48.9% | 48.5% | 49.4% [47.9–50.8] | | |
| **A 80–89** | 46.0% | 52.0% | 47.6% | **48.0%** [45.8–50.0] | 47.4% | 48.9% |
| A 90–94 | – | – | – | bo'lishi mumkin emas | | |
| **A 95–100** | 47.1% | 49.0% | 50.4% | **48.5%** [47.0–50.1] | 48.8% | 48.1% |
| **B 80–89** | 47.0% | 50.2% | 49.6% | **48.5%** [47.3–49.9] | 48.5% | 48.6% |
| **B 90–94** | 48.0% | 46.4% | 49.8% | **48.1%** [44.6–51.3] | 49.9% | 44.8% |
| **B 95–100** | 40.7% | 43.2% | 60.3% | **46.8%** [39.1–54.1] | 42.9% | 51.1% |

Foiz oshgani bilan yutish oshmaydi. Har bir agent alohida ham 47.4–49.1%, tasodifdan ishonchli farq yo'q (Structure TRAIN da tasodifdan past).

**O'rganilgan foiz:** agentlar ovozi, hajm va volatillikdan TRAIN da logistik model qurildi. Eng katta haqiqiy foiz: TRAIN 55.2%, VALID 54.9%, OOS 56.6%. 80% dan yuqori: 0 ta. VALID va OOS da aytilgan va haqiqiy foiz bog'lanmagan (masalan OOS: eng past guruh 43→48, eng yuqori 51→49).

**80% yutishni sun'iy olish mumkin:** TP 0.25R bo'lsa A 80%+ da yutish 75.7%, lekin PF 0.76, -969 $. Yuqori win rate foyda degani emas.

## 2. Savdolar (0.01 lot, SL 2 ATR, TP 3R)

| Guruh | Davr | Savdo | Yutuq | PF (R) | Expectancy | Sof | Pasayish |
|---|---|---|---|---|---|---|---|
| A 80%+ | TRAIN | 1056 | 34.8% | 1.00 | -0.002R | +87 $ | 155 $ |
| | VALID | 480 | 36.9% | 1.13 | +0.074R | +446 $ | 194 $ |
| | OOS | 663 | 36.5% | 1.04 | +0.022R | +471 $ | 684 $ |
| A 80–89 | TRAIN | 505 | 37.6% | 1.14 | +0.080R | +280 $ | 102 $ |
| | VALID | 227 | 41.0% | 1.20 | +0.105R | +367 $ | 127 $ |
| | OOS | 340 | 40.0% | 1.11 | +0.059R | +634 $ | 420 $ |
| | OOS BUY | 173 | 35.3% | 0.79 | -0.117R | -288 $ | 468 $ |
| | OOS SELL | 167 | 44.9% | 1.49 | +0.240R | +922 $ | 304 $ |
| A 95–100 | TRAIN | 1011 | 34.7% | 0.98 | -0.011R | +5 $ | 192 $ |
| | VALID | 484 | 37.0% | 1.10 | +0.056R | +198 $ | 224 $ |
| | OOS | 641 | 37.8% | 1.07 | +0.041R | +1233 $ | 379 $ |
| | OOS BUY | 337 | 37.4% | 0.98 | -0.010R | -1 $ | 531 $ |
| | OOS SELL | 304 | 38.2% | 1.18 | +0.096R | +1233 $ | 269 $ |
| B 80%+ | OOS | 699 | 35.5% | 0.99 | -0.008R | +351 $ | 828 $ |
| B 80–89 | OOS | 702 | 35.8% | 1.00 | 0.000R | +509 $ | 681 $ |
| B 90–94 | OOS | 200 | 39.0% | 1.03 | +0.015R | +474 $ | 498 $ |
| B 95–100 | OOS | 48 | 35.4% | 1.08 | +0.044R | -51 $ | 323 $ |

## 3. Sakkiz sinov

| Qoida | O'tdi | Walk-forward PF | OOS 95% oraliq | Barqaror to'plam | 2x xarajat OOS PF | Monte Carlo zarar |
|---|---|---|---|---|---|---|
| A 80%+ | 3/8 | 1.04 | -0.084 … +0.130R | 0/12 | 1.00 | 17% |
| A 80–89 | 7/8 | 1.13 | -0.073 … +0.191R | 2/12 | 1.04 | 9% |
| A 95–100 | 3/8 | 1.00 | -0.073 … +0.157R | 0/12 | 1.05 | 17% |
| B 80%+ | 2/8 | 0.99 | -0.114 … +0.098R | 1/12 | 0.96 | 40% |
| B 80–89 | 2/8 | 0.99 | -0.104 … +0.107R | 1/12 | 0.97 | 34% |
| B 90–94 | 2/8 | 0.96 | -0.172 … +0.218R | 0/12 | 0.99 | 38% |
| B 95–100 | 4/8 | 0.94 | -0.322 … +0.430R | 2/12 | 1.06 | 32% |

**A 80–89 (7/8) haqida:** qabul qilinmaydi. 12 to'plamdan 2 tasi foydali, OOS da BUY zararda, oraliq nolni o'z ichiga oladi va u 7 qoidadan eng yaxshisi (7 marta urinishda bittasi tasodifan yaxshi chiqishi mumkin). Bu guruhda doim bitta agent qarshi; to'liq rozilik (95–100) undan yomon. Ya'ni foiz oshgani natijani yaxshilamagan.

## 4. Takroriy signal
A 80%+ da 44 657 ta sham chegaradan yuqori, ulardan 2982 ta alohida signal, 2199 ta savdo (bitta pozitsiya qoidasi). Kuniga o'rtacha 2.5, eng ko'pi 6. Himoyasiz 2855 savdo bo'lardi. Bir tomonda 60 daqiqadan yaqin ikki signal: 0.

## 5. 80–89% uchun qo'shimcha shartlar
9 shart sinaldi. Qoida: TRAIN va VALID ikkalasida yaxshilasa qoladi, OOS tekshiradi.

- A: "Support/Resistance qarshi emas" va "volatillik 0.8–2x" qoldi. Birga: TRAIN PF 1.24, VALID 1.37, **OOS 0.96 (shartsiz 1.11)**.
- B: Trend rozi, Liquidity rozi, volatillik 0.8–2x qoldi. Birga: TRAIN 1.15, VALID 1.38, **OOS 0.94 (shartsiz 1.00)**.

Tanlangan shartlar yangi ma'lumotda yomonlashtirgan. **Isbotlangan qo'shimcha shart yo'q.**

## 6. Risk Manager bilan (2957 $, 0.5%, -15 $ / +40 $, 2 zarar)

| Qoida | OOS savdo | OOS sof | Butun davr sof | Pasayish | 0.01 lot ham katta (OOS) |
|---|---|---|---|---|---|
| A 80%+ | 121 | -14 $ | -23 $ | 437 $ | 535 |
| A 95–100 | 122 | +60 $ | +357 $ | 545 $ | 511 |
| B 80%+ | 127 | -126 $ | -129 $ | 544 $ | 565 |
| B 90–94 | 32 | +58 $ | -15 $ | 375 $ | 168 |
| B 95–100 | 8 | +34 $ | +108 $ | 130 $ | 40 |

Foiz 90% dan yuqori bo'lsa ham OOS signallarining taxminan 80% ini Risk Manager to'xtatardi. A 80–89 bu jadvalda alohida hisoblanmagan.

## 7. BOS Retest va Volatility Breakout bilan taqqoslash

| | Savdo (hammasi) | PF hammasi | PF OOS | Expectancy OOS |
|---|---|---|---|---|
| BOS Retest | 837 | 1.13 | 1.25 | +0.144R |
| Volatility Breakout | 559 | 1.15 | 1.66 | +0.322R |
| A 80%+ | 2199 | 1.04 | 1.04 | +0.022R |
| A 80–89 | 1072 | 1.14 | 1.11 | +0.059R |

Agent foizi shu ikki strategiya signaliga filtr bo'lsa (A, savdo tomonida):

| Strategiya | 80 dan past: hammasi / OOS PF | 80–89 | 95–100 |
|---|---|---|---|
| BOS Retest | 1.06 / 1.36 | 0.99 / 0.90 | 1.14 / 1.04 |
| Volatility Breakout | 1.02 / 1.86 | 1.84 / 1.99 (40 savdo) | 1.46 / 1.83 |

BOS Retest da filtr foyda bermaydi. Volatility Breakout da butun tarixda yuqori foiz yaxshiroq (80%+ TRAIN da ham foydali), lekin OOS da farq yo'q va bu natija ko'rilgandan keyin topilgan. Faraz, dalil emas.

## 8. Yo'l-yo'lakay topilgan
Support/Resistance agenti BUY va SELL uchun to'liq simmetrik emas: teskari narxlarda shamlarning 36% ida boshqa ovoz bergan, chunki darajalar pastdan yuqoriga guruhlanadi. Umumiy og'ish yo'q (BUY 1923, SELL 1962). Jonli kod o'zgartirilmagan.
