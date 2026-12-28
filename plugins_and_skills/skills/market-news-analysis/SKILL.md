---
name: market-news-analysis
description: Forex/gold/index/crypto market analysis: multi-timeframe trend, ATR, sessions in Tashkent time, economic calendar and news risk. Use for daily reports and next-session plans.
---

# Market, Price Action/SMC, Calendar & News Analysis (Skills #1, #2, #3, #8, #11)

1. Vaqt: broker server vaqti (MCP `get_time_information`; MetaQuotes-Demo = UTC+2 qishda), UTC va Toshkent (UTC+5). Bozor ochiq yoki yopiqligini aniqlang. Yopiq bo'lsa "jonli narx" demang.
2. Ma'lumot manbai va kechikishini yozing (MT5 broker > Yahoo proxy). Proxy narx broker CFD narxi emas.
3. Har instrument uchun: H4 va H1 trend (EMA50/200), M15 setup, ATR (H1, D1), spread, PDH/PDL, haftalik H/L, sessiya.
4. Kalendar: MT5 `economic_calendar_list_values` yoki ForexFactory JSON. Faqat High/Medium, Toshkent vaqtida.
5. Setup faqat TASDIQLANGAN strategiya qoidalaridan. Bunday strategiya bo'lmasa — **NO TRADE**. Har kuni savdo topishga urinmang.
