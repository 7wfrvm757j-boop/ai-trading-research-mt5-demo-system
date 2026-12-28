---
name: strategy-backtest-verification
description: Backtesting, performance analytics and fraud/strategy verification for trading ideas from social media. Use when a new strategy, reel or course claim is evaluated.
---

# Backtesting, Performance Analytics, Fraud Verification (Skills #7, #10, #12)

1. Manbani qayd eting: URL, muallif, sana, aynan nima tasdiqlangan (caption, video, rasm). Ko'rilmagan narsani ko'rdim demang.
2. Qizil bayroqlar: kafolatlangan yoki juda katta foiz, "comment X" lead-magnet, indikator yoki kurs sotish, backtest/jurnal yo'qligi, memecoin.
3. Qoidalarni algoritmga aylantiring. Manbada yo'q qoidani (TP, TF) OLDINDAN tanlang va belgilang — keyin moslashtirmang.
4. `backtests/python/run_all.py`: keyingi bar entry, SL-first, xarajat, cost > risk/3 skip.
5. Hisoblang: trades, win%, PF, expectancy R (net va gross), p-value, bootstrap CI, net%, maxDD, Sharpe, recovery, ketma-ket zararlar, savdo/oy.
6. Mezonlar: `backtests/ACCEPTANCE_CRITERIA.md`. Faqat win rate bo'yicha baholamang. Ma'lumot sifatini tekshiring (gap'lar, flat barlar).
