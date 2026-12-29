# BOS retest va Volatility breakout: alohida sinov (8 shart)

Shartlar sinovdan oldin yozilgan va keyin o'zgartirilmagan. Ma'lumot: MT5 testeridan 1 252 578 daqiqa, 2023-06-01 – 2026-12-25; 2025-12-01 dan real tiklar, undan oldin MT5 M1 shamlari (har daqiqada 4 ta hosil qilingan tik). Kod: `aurelia/research/two.mjs`.

| | BOS retest | Volatility breakout |
|---|---|---|
| **Natija** | **O'TMADI, 7/8** | **O'TMADI, 6/8** |
| O'tmagan shart | parametrlar barqaror emas (1/16) | TRAIN zararda; parametrlar barqaror emas (0/16) |
| TRAIN | PF 1.03, +0.017R | PF 0.94, −0.040R |
| VALID | PF 1.27, +0.170R | PF 1.12, +0.066R |
| OOS | 242 savdo, PF 1.25, +0.144R | 160 savdo, PF 1.66, +0.322R |
| OOS, 95% oraliq | −0.034 … +0.327R | +0.073 … +0.587R |
| Walk-forward | PF 1.05, +0.031R | PF 1.03, +0.015R |
| 2x xarajat, OOS | PF 1.17, +0.103R | PF 1.63, +0.308R |
| 2x xarajat, hammasi | PF 1.04, +0.029R | PF 1.07, +0.043R |
| MT5 real tik, OOS, 0.01 lot | 241 savdo, +389.01 $, PF 1.20 | 160 savdo, +1192.86 $, PF 1.77 |
| Yillar 2023/24/25/26 | −0.070 / +0.013 / +0.229 / +0.121R | −0.121 / −0.103 / +0.234 / +0.278R |

Xulosa: ikkalasi ham oxirgi ikki yilda foydali, lekin foyda bitta parametr to'plamiga bog'langan va 2023–24 da yo'q edi. Tasodif bo'lishi mumkin. OOS davri endi ko'rilgan, yangi dalil faqat oldinga qarab (order ochmasdan) kuzatishdan keladi.

## Robot va zanjir sinovlari (texnik, foyda isboti emas)

| Sinov | Natija |
|---|---|
| Robotning o'zi, MT5 tester, real tik, 2026-12 | 52/52 |
| Zanjir: agentlar → soxta tasdiq → darvoza → robot, 2026-10-01 … 12-23 | 24 buyruq: 23 tasida SL, TP, lot aynan bir xil, 1 tasini robot spred 0.59 $ uchun rad etdi |
| O'sha zanjirda yopilgan savdolar | 21 ta, 6 tasi foydada, jami +34.92 $; eng katta zarar 24.52 $ |
| Avtomatik testlar | 16/16 (PC, MT5 ma'lumotida) |
| Jonli demo aloqasi | 9/9, order ochilmagan |
