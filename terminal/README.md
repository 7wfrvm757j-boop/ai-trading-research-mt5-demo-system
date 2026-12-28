# XAUUSD terminal

Jonli MT5 ma'lumotini o'qiydigan, 12 agentli, faqat shu kompyuterda ochiladigan panel. **Order yubormaydi.**

```
MT5 + TAI_Bridge.mq5 (faqat o'qiydi)  →  Common\Files\AURELIA\*.json  →  server.mjs (12 agent)  →  http://127.0.0.1:8787
```

| Ish | Buyruq |
|---|---|
| Ishga tushirish | `tools\start_xau_terminal.ps1` (MT5 `tester\live_xau_terminal.ini` bilan ochiq bo'lishi kerak) |
| Testlar | `M1_DIR=<m1_real.csv papkasi> node --test test/terminal.test.mjs` |
| Broker tekshiruvi (order yuborilmaydi) | `node test/broker_check.mjs` |
| Qayta tiklanish testi | `node test/live_fault.mjs` |
| Tadqiqotni yangilash | `TAI_Dump` tester eksporti → `node research/run.mjs <papka> data` → `TAI_Replay` → `node research/compare.mjs <papka> data` |

**Bitta kod.** `lib/strategies.mjs` backtestda ham, jonli ekranda ham ishlaydi. Testda signallar bir xil chiqqan (MT5 ma'lumotida 436/436).

**Qaror tartibi.** Skaner → Hajm → Tuzilish → Tadqiqot → TP → Lot → Risk → Tekshiruvchi → Ijrochi → Stop qo'riqchisi → Jurnal → Bosh nazoratchi. BUY yoki SELL faqat hamma quyidagilar bajarilganda chiqadi: setup bor, strategiya 7 ta sinovdan va MT5 real tik tekshiruvidan o'tgan, 14 ta umumiy va 5 ta setup filtri ochiq, mustaqil tekshiruvchi rozi, 12 agent ONLINE. Hajm va Tuzilish agentlari faqat maslahat beradi, chunki ularning filtr sifatidagi foydasi sinalmagan.

**Qulflar.** Ko'prikda `InpDemoExecution=false`. `AURELIA\KILL` fayli (paneldagi qizil tugma) terminalni ham, demo robotni ham to'xtatadi. Server faqat 127.0.0.1 da tinglaydi. Telegram faqat `TELEGRAM_BOT_TOKEN` va `TELEGRAM_CHAT_ID` o'zgaruvchilari qo'yilsa ishlaydi; qiymatlar jurnalga yozilmaydi.

`data/` papkasi (jurnal, hisobotlar, simulyatsiya, tadqiqot natijalari) gitga qo'shilmaydi.
