# Expert Advisor versiyalari

| Fayl | Versiya | Sana | Holat | Kompilyatsiya |
|---|---|---|---|---|
| `TAI_S02_AsianBreakout_v0.1.mq5` + `../mql5/Include/TAI/TAI_Risk.mqh` | 0.1 | 2026-12-27 | **TEST HARNESS — demo chart'ga qo'yilmaydi** (strategiya mezondan o'tmagan) | MetaEditor build 6416: **0 errors, 1 warning** (68: `#property version '0.10'` Market formati — funksional emas), 1277 ms, X64 |

PC'dagi nusxa: `%APPDATA%\MetaQuotes\Terminal\<terminal-id>\MQL5\Experts\TRADING_AI\` (`.ex5` 50,566 bayt). Include: `MQL5\Include\TAI\TAI_Risk.mqh`.
Fayllarning MD5 summasi konteyner va PC'da bir xil ekani tekshirildi.

EA imkoniyatlari: risk-based lot (OrderCalcProfit + tick value cross-check, lot step/min/max, margin check), majburiy SL, TP, break-even, ATR trailing, spread filtri, sessiya filtri, yangilik filtri (MQL5 Calendar, fail-safe), kunlik/haftalik zarar limiti (restart'dan keyin global o'zgaruvchilardan tiklanadi), max pozitsiyalar, CSV jurnal (signal va fill narxi, spread, chiqishlar), xatolarni qayta urinish (requote/price changed), ulanish monitoringi, favqulodda to'xtatish, faqat demo/tester guard, OnTester custom criterion.
