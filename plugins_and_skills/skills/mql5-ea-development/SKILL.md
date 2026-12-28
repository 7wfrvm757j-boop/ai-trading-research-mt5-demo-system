---
name: mql5-ea-development
description: MQL5 Expert Advisor development and MT5 Strategy Tester workflow for TRADING_AI_PROJECT. Use when writing, compiling or backtesting EAs.
---

# MQL5 Development + MT5 Strategy Tester (Skills #5, #6)

1. Har bir EA `TAI_Risk.mqh` ni ishlatadi va `OnInit` da `TaiIsDemoOrTester()` tekshiradi.
2. Har bir versiya alohida fayl: `TAI_<ID>_<nom>_vX.Y.mq5`. Eski versiya ustiga yozilmaydi.
3. Kompilyatsiya: `MetaEditor64.exe /compile:"<mq5>" /inc:"<MQL5 papka>" /log:"<log>"`, yoki MCP `compile_file`. Natija "0 errors" bo'lishi shart; ogohlantirishlarni hujjatlashtiring.
4. Tester (MCP terminal): `tester_prepare_config` (Model = real ticks, deposit 10000 USD, haqiqiy leverage, ExecutionMode random delay) → `tester_prepare_inputs` (.set) → `tester_run_backtest` → `tester_wait` → `tester_get_report`.
5. Davrlar: TRAIN / VALID / OOS alohida (`backtests/ACCEPTANCE_CRITERIA.md`). OOS faqat bir marta ishlatiladi.
6. `ShutdownTerminal=1` ishlatmang — foydalanuvchining ishlayotgan terminali yopilib qoladi.
