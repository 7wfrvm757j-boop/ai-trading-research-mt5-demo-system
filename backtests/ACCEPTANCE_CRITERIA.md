# Strategiyani qabul qilish mezonlari (OLDINDAN belgilangan, 2026-12-27)

Strategiya **demo forward-test**ga faqat quyidagilarning HAMMASI bajarilsa o'tadi:

1. **Ma'lumot:** MT5 Strategy Tester, "Every tick based on real ticks", broker spetsifikatsiyasi, real spread, komissiya va swap bilan. Python testi faqat ikkinchi tekshiruv.
2. **Hajm:** TRAIN ≥ 100 savdo va OOS ≥ 30 savdo.
3. **Barqarorlik:** net expectancy xarajatdan keyin TRAIN, VALID va OOS ning **har birida** > +0.10R.
4. **Profit Factor ≥ 1.3** (yolg'iz o'zi yetarli emas) va **p < 0.05** (expectancy > 0 uchun t-test). Bootstrap 95% CI'ning quyi chegarasi > 0.
5. **Max equity drawdown ≤ 10%** (0.25% risk bilan). Ketma-ket zararlar soni hujjatlashtiriladi.
6. **Robustlik:** parametrlarni ±20% o'zgartirganda natija belgisi o'zgarmaydi; kamida 2 instrument yoki 2 xil bozor rejimida musbat.
7. **Xarajat sezgirligi:** spread ×1.5 bo'lganda ham expectancy > 0.
8. **Overfitting nazorati:** optimizatsiya faqat TRAIN'da; VALID'da tanlanadi; OOS bir marta, oxirida ishlatiladi. Sinalgan variantlar soni yoziladi.

**Demo → real** (13-bo'lim): kamida 100 demo savdo va kamida 4 hafta; demo natijasi backtest bilan statistik mos; jurnal to'liq; favqulodda to'xtatish sinalgan. **Shundan keyin ham real hisob faqat foydalanuvchining alohida, aniq roziligi bilan.**
