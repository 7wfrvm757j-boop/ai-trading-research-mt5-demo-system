---
name: trading-daily-journal
description: Daily trading report and trading journal format for TRADING_AI_PROJECT demo testing. Use at end/start of each trading day.
---

# Trading Journal + Daily Report (Skills #9)

Kunlik hisobot `daily_reports/YYYY-MM-DD.md`, 14 band: 1 bozor holati, 2 yangiliklar, 3 instrumentlar, 4 trend, 5 entry zona, 6 SL, 7 TP1/TP2, 8 R:R, 9 nega ishlashi mumkin, 10 bekor qilish sharti, 11 demo natija, 12 kunlik P/L, 13 drawdown, 14 ertangi xulosa.
Jurnal `trading_journal/journal.csv`: sana, strategiya, versiya, instrument, yo'nalish, signal narxi, fill narxi, slippage, spread, SL, TP, lot, risk%, natija R, natija $, chiqish sababi, izoh.
EA jurnali: `%APPDATA%\MetaQuotes\Terminal\Common\Files\TAI_journal_<magic>.csv` → har kuni nusxa oling.
Bir kunlik natija statistika emas.
