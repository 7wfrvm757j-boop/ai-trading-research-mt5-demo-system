# MT5 boshqaruv darajasi — tekshirilgan holat (2026-12-28)

Har bir imkoniyat alohida, dalil bilan. Hech bir REAL order yuborilmagan. Hech bir demo order ham yuborilmagan (signal yo'q).

| # | Imkoniyat | Holat | Qanday / dalil |
|---|---|---|---|
| 1 | MT5 terminalga ulanish | ✅ CLI/MQL5 orqali · ❌ MCP orqali | Terminal ishga tushirildi/yopildi (`/config`), jurnal o'qildi. MCP: 401 (token yo'q) |
| 2 | Hisob turi va ulanish | ✅ | `TAI_Snapshot`: mode=DEMO, MetaQuotes-Demo, connected=1, balans 3 000 USD, 1:100. Login yashirildi |
| 3 | EURUSD, USDJPY, XAUUSD narxlari | ✅ | Bid/ask/spread, tick yoshi 0–2 s (`demo_results/2026-12-28_snapshot.txt`) |
| 4 | M15 tarix | ✅ | Har biri 500 bar, `SERIES_SYNCHRONIZED=1`; H1/H4/D1/W1 ham |
| 5 | Strategy Tester backtest | ✅ (M1 OHLC) · ⏳ real ticks | `terminal64.exe /config:...ini` → HTML hisobot. Real-tick tarix yuklash juda sekin (~2 soat+) |
| 6 | Natijani saqlash va mustaqil tekshirish | ✅ | `tools/parse_mt5_report.js` + `tools/mt5_deals_stats.js` → MT5 bilan bir xil (293 savdo, +682.74, PF 1.17) |
| 7 | MetaEditor kompilyatsiya | ✅ CLI · ❌ MCP | `MetaEditor64.exe /compile` → S01: 0 xato, S02: 0 xato, Snapshot: 0 xato. metaeditor MCP: MetaEditor yopiq |
| 8 | EA'ni demo grafikka qo'yish | ✅ | S01 XAUUSD H1 da `loaded successfully`, `algo_allowed=1`, SPEC/ACCOUNT jurnalga yozildi |
| 9 | Iqtisodiy kalendar | ✅ | `CalendarValueHistory` 141 qiymat; FOMC Minutes MT5'da MED → filtr nom bo'yicha ham bloklaydigan qilindi |
| 10 | Order ochish/yopish/o'zgartirish (demo) | ⚠️ kod tayyor, sinalmagan | EA'da CTrade bor; hozir signal yo'q, 3 000 USD'da 0.01 lot risk chegarasidan katta |
| 11 | Real hisob | 🚫 ataylab bloklangan | `TaiIsDemoOrTester()` real hisobda `INIT_FAILED` beradi |

## Cheklovlar
- MCP tokeni faqat MT5 oynasidagi **Generate** tugmasi bilan yaratiladi (hisob egasi bosqichi).
- Grafik/terminal sozlamasini o'zgartirish uchun terminal qayta ishga tushiriladi (bir necha soniya ulanish uziladi).
- Terminal bitta: Strategy Tester `/config` bilan ishlaganda jonli EA to'xtaydi (`ShutdownTerminal=1`), keyin qayta yoqiladi.
- Kompyuter soat mintaqasi GMT−8; server UTC+2; Toshkent UTC+5.

## Tuzatilgan xatolar (shu sessiyada)
1. Tester ham, demo ham bitta `TAI_journal_<magic>.csv` ga yozardi → tester endi `TESTER_` prefiksli faylga yozadi.
   Eski aralash fayl `TAI_journal_2026001_tester_and_demo_mixed_upto_2026-12-28.csv` nomi bilan arxivlandi.
2. Yangilik filtri faqat HIGH ni bloklardi, MT5 esa FOMC Minutes'ni MED deb belgilaydi → MED + kalit so'z
   (FOMC, Fed, Interest Rate, Nonfarm, CPI, PCE, GDP, Powell, ECB Press, BoJ) ham bloklanadi.

## 2026-12-29: XAUUSD terminal

| Yo'l | Holat | Dalil |
|---|---|---|
| O'qish: narx, hisob, pozitsiya, kalendar | Ishlayapti (`TAI_Bridge.mq5`, fayl orqali) | 12/12 agent ONLINE, jonli demo ma'lumot |
| Orderni broker tekshiruvi (`OrderCheck`, yuborilmaydi) | Ishlayapti | `broker_check.mjs` 7/7 |
| Terminaldan order yuborish | **Qulflangan** (`InpDemoExecution=false`) | "send" buyrug'i rad etildi |
| Server o'chsa qayta tiklanish | Ishlayapti | `live_fault.mjs`: 1.4 s |
| Kill switch, terminalda | Avtomatik testda sinalgan | `terminal.test.mjs` |
| Kill switch, demo robotda (v0.55) | Kompilyatsiya qilingan, **jonli sinalmagan** | Sinov kutilayotgan orderni o'chirgan bo'lardi |
| Rasmiy MT5 MCP | **Ulanmagan** (HTTP 401) | Token foydalanuvchi tomonidan yaratiladi |
| Telegram ogohlantirish | Yoqilmagan, sinalmagan | Token qo'yilmagan |
| Windows yoqilganda avtomatik ishga tushish | Sozlanmagan | Qo'lda: `tools\start_xau_terminal.ps1` |

## 2026-12-29: AURELIA tizimi

| Yo'l | Holat | Dalil |
|---|---|---|
| 12 agent, bitta snapshot | Ishlayapti, jonli | 12/12 ONLINE, bir xil snapshot ID |
| Claude mustaqil qarori | Ishlayapti, **qo'lda** | 2 ta jonli holat; birinchisida Liquidity agentining xatosi topildi va tuzatildi |
| Claude avtomatik chaqiruvi | **Yoqilmagan** | Faqat soxta javob bilan sinalgan |
| Buyruqning robotga yetishi | Ishlayapti, jonli | `live_check.mjs` 9/9, javob 0.3–0.5 s |
| Order ochish, SL, TP, lot | **Faqat MT5 testerida** (real tik) | 52/52 va 23/24; demo hisobda bu robot order ochmagan |
| Kill Switch paneldan robotgacha | Ishlayapti, jonli | robot `killed=true` qaytardi; kutilayotgan orderni o'chirishi testerda sinalgan |
| MT5 aloqasi uzilishi, REAL hisob rad etilishi | Testerda, sun'iy holat bilan | Jonli uzilish sinalmagan |
| Yopilgandan keyin qayta tiklanish | Ishlayapti, jonli | 1.3 s |

MT5 testeri ini faylida yozilmagan parametrni oldingi sinovdan eslab qoladi. Shuning uchun AURELIA sozlamalarida hamma parametr yozilgan.
