# Setup Atlas (PDF) va awesome-claude-trading (GitHub) — tekshiruv, 2026-12-28

**Manbalar:** `The Setup Atlas` (@jantje.algo, 14 bet, foydalanuvchi yuborgan PDF; muallif natijalari mustaqil tasdiqlanmagan) va `github.com/RitOnchain/awesome-claude-trading` @ 4c1ddb2 (MIT).

**Xavfsizlik:** barcha Python fayllar (13 skript + qtlib) va 5 ta buyruq o'qildi/ko'rildi; tarmoq faqat yfinance orqali narx yuklash, order yuborish yoki kalit so'rash yo'q. Kompyuterga hech narsa o'rnatilmadi; qtlib faqat bulutli konteynerda ishlatildi. quants.md dagi tashqi MCP/skill'lar o'rnatilmadi.

**Oltin testi:** Yahoo GC=F (D1 20 yil, H1/H4 2.4 yil), signal keyingi barda bajariladi, xarajat 2 bps/aylanma, swap hisobga olinmagan. 15 qoida sinaldi, sozlama tanlanmagan.

```
D1 2006-12-28 2026-12-28 5031 | H1 2024-08-06 13727 | H4 3717
buy & hold D1                      yrs  20.0 | full CAGR   9.08 Sh  0.56 t  2.52 DD -44.36 | first70 Sh  0.52 | last30 Sh  0.67 CAGR  11.44 | turn/yr 0
repo: TSMOM 12m L/S vol10          yrs  19.0 | full CAGR   4.47 Sh  0.46 t  1.99 DD -27.34 | first70 Sh  0.38 | last30 Sh  0.63 CAGR   6.44 | turn/yr 3
repo: 10-month MA filter           yrs  19.1 | full CAGR    6.4 Sh  0.49 t  2.14 DD -36.47 | first70 Sh   0.4 | last30 Sh  0.67 CAGR  10.07 | turn/yr 2
repo: MA50 trend (crypto rule)     yrs  19.8 | full CAGR   3.99 Sh  0.36 t  1.58 DD -45.82 | first70 Sh  0.12 | last30 Sh  0.84 CAGR  12.04 | turn/yr 18
repo: short-term reversal 5d       yrs  19.9 | full CAGR   -4.4 Sh -0.15 t -0.67 DD -63.24 | first70 Sh -0.06 | last30 Sh -0.35 CAGR  -8.06 | turn/yr 99
atlas14/21: Donchian D1 20/10 L/S  yrs  19.9 | full CAGR  -0.66 Sh  0.04 t  0.18 DD -56.69 | first70 Sh -0.04 | last30 Sh  0.22 CAGR   2.31 | turn/yr 16
atlas21: Turtle D1 55/20 L/S       yrs  19.7 | full CAGR   -0.9 Sh  0.02 t  0.07 DD -64.91 | first70 Sh -0.19 | last30 Sh  0.45 CAGR   6.08 | turn/yr 7
atlas21: Turtle D1 55/20 long only yrs  19.7 | full CAGR   3.48 Sh  0.35 t  1.54 DD -33.84 | first70 Sh  0.18 | last30 Sh  0.66 CAGR   8.71 | turn/yr 4
atlas31: Turtle Soup D1            yrs  19.8 | full CAGR  -1.36 Sh -0.06 t -0.28 DD -43.96 | first70 Sh -0.05 | last30 Sh -0.09 CAGR  -1.99 | turn/yr 27
atlas17: streak fade 3d, hold 1    yrs  19.9 | full CAGR   0.56 Sh  0.11 t  0.48 DD -26.87 | first70 Sh  0.09 | last30 Sh  0.14 CAGR   0.87 | turn/yr 58
atlas17: streak fade 4d, hold 2    yrs  19.8 | full CAGR  -0.02 Sh  0.04 t  0.16 DD -36.74 | first70 Sh -0.05 | last30 Sh  0.21 CAGR    1.5 | turn/yr 27
buy & hold H1                      yrs   2.4 | full CAGR  17.42 Sh  0.81 t  1.25 DD -37.89 | first70 Sh  1.85 | last30 Sh -1.55 CAGR -32.73 | turn/yr 0
atlas14: Donchian H4 20/10 L/S     yrs   2.4 | full CAGR  -2.42 Sh -0.01 t -0.02 DD -26.87 | first70 Sh  0.15 | last30 Sh -0.44 CAGR   -9.8 | turn/yr 85
atlas14: Donchian H4 55/20 L/S     yrs   2.4 | full CAGR  -6.64 Sh -0.26 t -0.39 DD -30.38 | first70 Sh  0.24 | last30 Sh -1.49 CAGR -25.55 | turn/yr 43
atlas14: Donchian H1 20/10 L/S     yrs   2.4 | full CAGR  19.23 Sh  0.96 t  1.48 DD -17.76 | first70 Sh  1.39 | last30 Sh -0.02 CAGR  -2.57 | turn/yr 295
atlas14: Donchian H1 55/20 L/S     yrs   2.4 | full CAGR   9.38 Sh  0.56 t  0.86 DD -15.97 | first70 Sh   0.9 | last30 Sh -0.24 CAGR   -6.3 | turn/yr 138
atlas31: Turtle Soup H4            yrs   2.4 | full CAGR -12.44 Sh -0.92 t -1.41 DD -34.05 | first70 Sh -1.53 | last30 Sh  0.45 CAGR    5.5 | turn/yr 179
```

**Xulosa:** hech bir qoida D1 da oddiy "sotib ol va ushla"dan yaxshi emas; H1/H4 dagi 5 qoidadan 4 tasi oxirgi 30% da zararda, beshinchisi butun davrda zararda. Robotga qo'shilmadi.
