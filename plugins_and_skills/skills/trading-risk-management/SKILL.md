---
name: trading-risk-management
description: Risk management for TRADING_AI_PROJECT: position sizing, daily/weekly loss limits, max positions, no martingale/grid. Use before any order, EA change or demo plan.
---

# Trading Risk Management (Skills #4)

Har bir savdo rejasi yoki EA o'zgarishidan oldin tekshiring:
1. Hisob DEMO ekanini tasdiqlang (MCP `get_trading_account_info` → trade mode, yoki terminal jurnali). Real bo'lsa — TO'XTANG, foydalanuvchidan alohida ruxsat so'rang.
2. Risk ≤ 0.5% (standart 0.25%). Lot = floor(Balance×risk / |OrderCalcProfit(1 lot, entry→SL)| / step) × step. Lot < min bo'lsa — savdo yo'q.
3. Kunlik zarar < 1.5%, haftalik < 3%, ochiq pozitsiyalar < 3.
4. SL majburiy. Averaging, martingale, grid yo'q.
5. Spread ≤ instrument chegarasi; yuqori ta'sirli yangilikka ±30 daqiqa qolgan bo'lsa — savdo yo'q.
6. Natijani `trading_journal/` ga yozing: signal narxi, fill narxi, slippage, spread.
Tekshiruv: har bir band uchun "OK / FAIL + sabab" yozing. Bitta FAIL bo'lsa ham — NO TRADE.
