# XAUUSD: 9 strategiya, bitta qoida to'plami (2026-12-29)

**Xulosa: 0/9 o'tdi.** Terminal hech qaysi strategiyaga BUY/SELL berishga ruxsat bermaydi.

- Ma'lumot: MT5 tester eksporti (MetaQuotes-Demo), 2023-06-01…2026-12-25, 1.25 mln daqiqa. 2025-12 dan real tik, undan oldin M1 OHLC (daqiqasiga 4 tik).
- Bo'linish: TRAIN 2023-06…2025-02, VALID 2025-03…2025-11, OOS 2025-12…2026-12. Parametr faqat TRAIN da tanlangan. Jami 122 to'plam.
- Xarajat: brokerning haqiqiy spredi + 0.05 $ sirpanish + 0.06 $ komissiya. SL va TP bir daqiqada tegsa, SL hisoblanadi. 22:45 da yopiladi.
- 7 ta shart natijadan oldin belgilangan va keyin o'zgartirilmagan.

| Strategiya | PF TRAIN | PF VALID | PF OOS | OOS savdo | OOS o'rtacha | Walk-forward PF | Barqaror parametrlar | O'tgan shart |
|---|---|---|---|---|---|---|---|---|
| Osiyo diapazoni: soxta buzilish | 0.91 | 0.88 | 0.89 | 61 | −0.081R | 0.80 | 0% | 0/7 |
| London breakout | 1.02 | 0.93 | 0.95 | 113 | −0.024R | 0.85 | 0% | 1/7 |
| Pullback, trend davomi | 0.98 | 1.13 | 1.09 | 214 | +0.036R | 0.87 | 0% | 3/7 |
| Likvidlik olinishi | 0.81 | 1.20 | 1.12 | 218 | +0.066R | 0.97 | 0% | 4/7 |
| **BOS retest (trend davomi)** | 1.03 | 1.27 | 1.25 | 242 | +0.144R | 1.05 | 6% | **6/7** |
| Volatillik breakout | 0.94 | 1.12 | 1.66 | 160 | +0.322R | 1.03 | 0% | 5/7 |
| Impuls, keyin qaytish | 0.99 | 0.95 | 1.07 | 229 | +0.029R | 0.91 | 0% | 1/7 |
| Nyu-York ochilishi: retest | 0.78 | 1.19 | 0.97 | 107 | −0.019R | 1.04 | 0% | 2/7 |
| Kechagi tepa/past | 0.97 | 0.91 | 0.91 | 325 | −0.067R | 0.85 | 0% | 0/7 |

BOS retest ham kuchli dalil emas: OOS t = 1.4, 122 to'plam sinalgandan keyin bu tasodif bo'lishi mumkin. BOS retest va Volatillik breakout faqat simulyatsiyada kuzatiladi.

## Simulyatorni MT5 real tiklari bilan tekshirish
Birinchi taqqoslash simulyatordagi xatoni topdi: broker sessiyasi 2026-yil martdan 23:00 da tugaydi, kod esa 23:45 ni kutgan. Tuzatilgandan keyin (0.01 lot, OOS):

| | Simulyator | MT5 real tik | 1 $ ichida mos |
|---|---|---|---|
| BOS retest | +370 $ | +389 $ | 233/242 |
| Volatillik breakout | +1183 $ | +1193 $ | 156/160 |

Qolgan 7 strategiya tuzatishdan keyin MT5 da alohida qayta o'ynatilmagan.

## Chiqish usullari
Breakeven, 1R trailing va uchga bo'lib yopish BOS retestda oddiy TP dan yomon chiqdi (VALID: 0.170R, 0.056R, 0.010R, 0.090R). Trailing shuning uchun o'chiq. EMA trend filtri tuzilish filtridan biroz yaxshi, lekin TRAIN da ikkalasi ham manfiy.

## O'lchangan chastotalar
- Impulsdan keyin 50% davom etish 50% qaytishdan oldin keladi: 1000–2000 punkt 50% (48–53, n=1166), 2000 punktdan katta 53% (50–56, n=1113). Bu deyarli tanga tashlash.
- 4 soat ichida kamida 38% qaytish: 72% (n=1251 va 1240).
- 2 soatlik diapazon buzilishi 1 soatda qaytib kiradi (soxta): 55% (n=3657); hajm 1.5x dan yuqori bo'lsa 49%, o'rtachadan past bo'lsa 60%.

## Hozirgi demo robot (NY + PDHL) uzoq tarixda
2023-06…2025-11, MT5 tester (M1 OHLC): 1215 savdo, **−143.90 $**, PF 0.99, eng katta tushish 534 $ (mablag' bo'yicha 16.6%, balans bo'yicha 16.4%). Oldingi 2025-12…2026-12 natijalari (PF 1.05–1.20) shu bilan birga o'qilishi kerak: robotda isbotlangan ustunlik yo'q.
