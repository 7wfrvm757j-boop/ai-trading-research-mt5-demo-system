# Impulsda 0.01 lot, 2/3/5 USD da yopish, kuniga 10 tagacha (foydalanuvchi qoidasi)

Ma'lumot: Binance XAUUSDT futures 1 daqiqalik (ochiq), 2025-12-11...2026-12-27. Bu MT5 narxi emas, unga yaqin bozor. Spred 0.15 USD, vaqt 03-21 server, sham ichida SL ham TP ham tegsa SL birinchi hisoblanadi, 2 soatda majburiy yopish.
Impuls: 5 daqiqada 1.5 yoki 2.5 x M5 ATR. m13 = darhol impuls tomonga, m14 = 30-60% qaytishdan keyin impuls tomonga, m15 = impuls to'xtagach qarshi tomonga. need = SL/(SL+TP), taxminiy zarur yutuq foizi. Natija 0.01 lot uchun USD.
MT5 haqiqiy tick testi (imp_c) tugamadi: sinov yadrolari yurish paytida o'chirilgan, natija yo'q.

Xulosa: 54 variantning birortasi ham uchala davrda musbat emas. Demo robotga qo'shilmadi.

```
imp1.5 m13 sl3.0 tp2 need=60% | Dec-Apr n=993 9.8/day win=54% -292$ | May-Aug n=868 10.0/day win=56% -177$ | Sep-Dec n=838 10.0/day win=55% -181$
imp1.5 m13 sl3.0 tp3 need=50% | Dec-Apr n=994 9.8/day win=45% -279$ | May-Aug n=867 10.0/day win=47% -139$ | Sep-Dec n=838 10.0/day win=47% -145$
imp1.5 m13 sl3.0 tp5 need=38% | Dec-Apr n=990 9.8/day win=35% -217$ | May-Aug n=866 10.0/day win=35% -156$ | Sep-Dec n=838 10.0/day win=36% -78$
imp1.5 m13 sl4.5 tp2 need=69% | Dec-Apr n=993 9.8/day win=65% -256$ | May-Aug n=865 9.9/day win=65% -210$ | Sep-Dec n=838 10.0/day win=65% -194$
imp1.5 m13 sl4.5 tp3 need=60% | Dec-Apr n=994 9.8/day win=56% -279$ | May-Aug n=861 9.9/day win=57% -159$ | Sep-Dec n=838 10.0/day win=58% -91$
imp1.5 m13 sl4.5 tp5 need=47% | Dec-Apr n=990 9.8/day win=45% -220$ | May-Aug n=858 9.9/day win=46% -115$ | Sep-Dec n=834 9.9/day win=48% +50$
imp1.5 m13 sl6.0 tp2 need=75% | Dec-Apr n=991 9.8/day win=71% -231$ | May-Aug n=862 9.9/day win=71% -279$ | Sep-Dec n=835 9.9/day win=72% -147$
imp1.5 m13 sl6.0 tp3 need=67% | Dec-Apr n=991 9.8/day win=65% -87$ | May-Aug n=860 9.9/day win=64% -169$ | Sep-Dec n=835 9.9/day win=65% -76$
imp1.5 m13 sl6.0 tp5 need=55% | Dec-Apr n=982 9.7/day win=54% -45$ | May-Aug n=852 9.8/day win=54% -31$ | Sep-Dec n=827 9.8/day win=54% +8$
imp1.5 m14 sl3.0 tp2 need=60% | Dec-Apr n=918 9.1/day win=52% -347$ | May-Aug n=834 9.6/day win=55% -192$ | Sep-Dec n=788 9.4/day win=57% -104$
imp1.5 m14 sl3.0 tp3 need=50% | Dec-Apr n=919 9.1/day win=44% -313$ | May-Aug n=834 9.6/day win=45% -247$ | Sep-Dec n=785 9.3/day win=48% -78$
imp1.5 m14 sl3.0 tp5 need=38% | Dec-Apr n=914 9.0/day win=34% -226$ | May-Aug n=833 9.6/day win=33% -278$ | Sep-Dec n=780 9.3/day win=37% -30$
imp1.5 m14 sl4.5 tp2 need=69% | Dec-Apr n=916 9.1/day win=63% -360$ | May-Aug n=831 9.6/day win=65% -230$ | Sep-Dec n=782 9.3/day win=66% -141$
imp1.5 m14 sl4.5 tp3 need=60% | Dec-Apr n=916 9.1/day win=56% -301$ | May-Aug n=830 9.5/day win=55% -293$ | Sep-Dec n=776 9.2/day win=57% -132$
imp1.5 m14 sl4.5 tp5 need=47% | Dec-Apr n=911 9.0/day win=45% -180$ | May-Aug n=824 9.5/day win=43% -323$ | Sep-Dec n=771 9.2/day win=47% -10$
imp1.5 m14 sl6.0 tp2 need=75% | Dec-Apr n=916 9.1/day win=69% -444$ | May-Aug n=825 9.5/day win=72% -185$ | Sep-Dec n=779 9.3/day win=73% -105$
imp1.5 m14 sl6.0 tp3 need=67% | Dec-Apr n=912 9.0/day win=62% -368$ | May-Aug n=822 9.4/day win=63% -290$ | Sep-Dec n=773 9.2/day win=66% -25$
imp1.5 m14 sl6.0 tp5 need=55% | Dec-Apr n=904 9.0/day win=52% -291$ | May-Aug n=815 9.4/day win=52% -257$ | Sep-Dec n=760 9.0/day win=55% +78$
imp1.5 m15 sl3.0 tp2 need=60% | Dec-Apr n=923 9.2/day win=56% -169$ | May-Aug n=861 9.9/day win=57% -143$ | Sep-Dec n=829 9.9/day win=59% -45$
imp1.5 m15 sl3.0 tp3 need=50% | Dec-Apr n=921 9.2/day win=48% -95$ | May-Aug n=861 9.9/day win=47% -147$ | Sep-Dec n=829 9.9/day win=50% -10$
imp1.5 m15 sl3.0 tp5 need=38% | Dec-Apr n=918 9.2/day win=38% +3$ | May-Aug n=858 9.9/day win=37% -38$ | Sep-Dec n=828 9.9/day win=38% +22$
imp1.5 m15 sl4.5 tp2 need=69% | Dec-Apr n=923 9.2/day win=67% -155$ | May-Aug n=859 9.9/day win=65% -237$ | Sep-Dec n=829 9.9/day win=66% -147$
imp1.5 m15 sl4.5 tp3 need=60% | Dec-Apr n=918 9.2/day win=59% -97$ | May-Aug n=859 9.9/day win=55% -294$ | Sep-Dec n=829 9.9/day win=57% -163$
imp1.5 m15 sl4.5 tp5 need=47% | Dec-Apr n=911 9.1/day win=47% -59$ | May-Aug n=853 9.8/day win=45% -164$ | Sep-Dec n=828 9.9/day win=45% -190$
imp1.5 m15 sl6.0 tp2 need=75% | Dec-Apr n=921 9.2/day win=72% -214$ | May-Aug n=858 9.9/day win=70% -353$ | Sep-Dec n=828 9.9/day win=74% -76$
imp1.5 m15 sl6.0 tp3 need=67% | Dec-Apr n=915 9.2/day win=65% -159$ | May-Aug n=858 9.9/day win=61% -399$ | Sep-Dec n=828 9.9/day win=65% -91$
imp1.5 m15 sl6.0 tp5 need=55% | Dec-Apr n=907 9.1/day win=54% -82$ | May-Aug n=852 9.8/day win=51% -321$ | Sep-Dec n=825 9.8/day win=53% -122$
imp2.5 m13 sl3.0 tp2 need=60% | Dec-Apr n=264 2.8/day win=40% -263$ | May-Aug n=206 2.4/day win=55% -48$ | Sep-Dec n=186 2.3/day win=52% -74$
imp2.5 m13 sl3.0 tp3 need=50% | Dec-Apr n=264 2.8/day win=37% -207$ | May-Aug n=207 2.4/day win=49% -11$ | Sep-Dec n=185 2.3/day win=46% -42$
imp2.5 m13 sl3.0 tp5 need=38% | Dec-Apr n=264 2.8/day win=33% -107$ | May-Aug n=205 2.4/day win=35% -43$ | Sep-Dec n=185 2.3/day win=36% -30$
imp2.5 m13 sl4.5 tp2 need=69% | Dec-Apr n=260 2.7/day win=52% -290$ | May-Aug n=205 2.4/day win=67% -26$ | Sep-Dec n=183 2.3/day win=61% -92$
imp2.5 m13 sl4.5 tp3 need=60% | Dec-Apr n=260 2.7/day win=47% -262$ | May-Aug n=206 2.4/day win=61% +16$ | Sep-Dec n=182 2.3/day win=54% -67$
imp2.5 m13 sl4.5 tp5 need=47% | Dec-Apr n=259 2.7/day win=39% -204$ | May-Aug n=204 2.4/day win=48% -1$ | Sep-Dec n=182 2.3/day win=43% -75$
imp2.5 m13 sl6.0 tp2 need=75% | Dec-Apr n=258 2.7/day win=62% -259$ | May-Aug n=204 2.4/day win=71% -72$ | Sep-Dec n=180 2.2/day win=68% -88$
imp2.5 m13 sl6.0 tp3 need=67% | Dec-Apr n=258 2.7/day win=54% -267$ | May-Aug n=204 2.4/day win=65% -38$ | Sep-Dec n=177 2.2/day win=64% -30$
imp2.5 m13 sl6.0 tp5 need=55% | Dec-Apr n=256 2.7/day win=46% -216$ | May-Aug n=202 2.4/day win=54% -13$ | Sep-Dec n=177 2.2/day win=53% -19$
imp2.5 m14 sl3.0 tp2 need=60% | Dec-Apr n=205 2.3/day win=45% -157$ | May-Aug n=149 2.1/day win=58% -17$ | Sep-Dec n=139 1.9/day win=55% -41$
imp2.5 m14 sl3.0 tp3 need=50% | Dec-Apr n=205 2.3/day win=39% -145$ | May-Aug n=148 2.1/day win=49% -6$ | Sep-Dec n=139 1.9/day win=44% -53$
imp2.5 m14 sl3.0 tp5 need=38% | Dec-Apr n=204 2.2/day win=34% -68$ | May-Aug n=148 2.1/day win=41% +44$ | Sep-Dec n=139 1.9/day win=32% -65$
imp2.5 m14 sl4.5 tp2 need=69% | Dec-Apr n=204 2.2/day win=55% -186$ | May-Aug n=149 2.1/day win=68% -14$ | Sep-Dec n=139 1.9/day win=65% -45$
imp2.5 m14 sl4.5 tp3 need=60% | Dec-Apr n=203 2.2/day win=50% -163$ | May-Aug n=148 2.1/day win=60% +2$ | Sep-Dec n=139 1.9/day win=53% -79$
imp2.5 m14 sl4.5 tp5 need=47% | Dec-Apr n=202 2.2/day win=44% -80$ | May-Aug n=148 2.1/day win=50% +41$ | Sep-Dec n=139 1.9/day win=43% -62$
imp2.5 m14 sl6.0 tp2 need=75% | Dec-Apr n=204 2.2/day win=62% -203$ | May-Aug n=148 2.1/day win=74% -8$ | Sep-Dec n=139 1.9/day win=72% -38$
imp2.5 m14 sl6.0 tp3 need=67% | Dec-Apr n=203 2.2/day win=56% -193$ | May-Aug n=147 2.1/day win=67% +0$ | Sep-Dec n=139 1.9/day win=62% -59$
imp2.5 m14 sl6.0 tp5 need=55% | Dec-Apr n=202 2.2/day win=50% -121$ | May-Aug n=147 2.1/day win=59% +81$ | Sep-Dec n=139 1.9/day win=53% -25$
imp2.5 m15 sl3.0 tp2 need=60% | Dec-Apr n=198 2.2/day win=62% +22$ | May-Aug n=186 2.3/day win=56% -31$ | Sep-Dec n=163 2.1/day win=57% -23$
imp2.5 m15 sl3.0 tp3 need=50% | Dec-Apr n=198 2.2/day win=55% +54$ | May-Aug n=186 2.3/day win=44% -64$ | Sep-Dec n=163 2.1/day win=48% -17$
imp2.5 m15 sl3.0 tp5 need=38% | Dec-Apr n=196 2.2/day win=48% +153$ | May-Aug n=185 2.3/day win=34% -49$ | Sep-Dec n=162 2.1/day win=38% +4$
imp2.5 m15 sl4.5 tp2 need=69% | Dec-Apr n=197 2.2/day win=73% +52$ | May-Aug n=186 2.3/day win=67% -28$ | Sep-Dec n=162 2.1/day win=65% -37$
imp2.5 m15 sl4.5 tp3 need=60% | Dec-Apr n=195 2.2/day win=68% +119$ | May-Aug n=186 2.3/day win=53% -91$ | Sep-Dec n=162 2.1/day win=57% -38$
imp2.5 m15 sl4.5 tp5 need=47% | Dec-Apr n=195 2.2/day win=61% +242$ | May-Aug n=185 2.3/day win=44% -54$ | Sep-Dec n=161 2.1/day win=47% -6$
imp2.5 m15 sl6.0 tp2 need=75% | Dec-Apr n=196 2.2/day win=77% +40$ | May-Aug n=185 2.3/day win=73% -25$ | Sep-Dec n=161 2.1/day win=71% -40$
imp2.5 m15 sl6.0 tp3 need=67% | Dec-Apr n=193 2.2/day win=73% +108$ | May-Aug n=185 2.3/day win=60% -103$ | Sep-Dec n=161 2.1/day win=63% -53$
imp2.5 m15 sl6.0 tp5 need=55% | Dec-Apr n=193 2.2/day win=65% +221$ | May-Aug n=184 2.3/day win=51% -78$ | Sep-Dec n=160 2.1/day win=54% -14$
```
