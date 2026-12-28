# Risk siyosati — v0.1 (2026-12-27)

Bu qoidalar `mql5/Include/TAI/TAI_Risk.mqh` kodida majburiy qilib qo'yilgan. Kod ichidagi qat'iy cheklovlarni input orqali o'chirib bo'lmaydi.

| Qoida | Qiymat | Kodda qanday |
|---|---|---|
| Faqat DEMO / Strategy Tester | qat'iy | `TaiIsDemoOrTester()`: real hisobda `INIT_FAILED`. Input bilan o'chirib bo'lmaydi |
| Risk / savdo | 0.25% (standart), maksimum 0.5% | `TAI_HARD_MAX_RISK_PCT 0.5`. Kattaroq input avtomatik 0.5% ga tushiriladi |
| Kunlik maksimal zarar | 1.5% equity | Kun boshidagi equity'dan hisoblanadi. Chegaraga yetganda yangi savdo yo'q; `CloseOnLimit=true` bo'lsa pozitsiyalar yopiladi |
| Haftalik maksimal zarar | 3% equity | Dushanba 00:00 (server vaqti) dan hisoblanadi |
| Bir vaqtda ochiq pozitsiyalar | ≤ 3 | Barcha TAI EA'lar uchun umumiy (magic blok 2026xxx) |
| Stop Loss | majburiy | SL'siz order yuborilmaydi; lot SL masofasidan hisoblanadi |
| Martingale / grid / averaging | taqiqlangan | Bitta signal → bitta pozitsiya; lot faqat balans va SL masofasiga bog'liq |
| Spread filtri | `InpMaxSpreadPts` | Instrument bo'yicha sozlanadi |
| Yangiliklar | ±30 daqiqa yuqori ta'sirli voqea | MQL5 Calendar; kalendar ishlamasa savdo bloklanadi (fail-safe). Tester'da ishlamaydi — bu backtest natijasining cheklovi |
| Favqulodda to'xtatish | `TAI_EMERGENCY_STOP=1` global o'zgaruvchi (F3) yoki input | Barcha TAI pozitsiyalari yopiladi, savdo to'xtaydi |
| Ulanish | `TERMINAL_CONNECTED`, AutoTrading ruxsati | Uzilish va tiklanish jurnalga yoziladi |

## Lot hisoblash formulasi

```
riskMoney  = Balance × risk%
lossPerLot = |OrderCalcProfit(type, symbol, 1.0 lot, entry, SL)|      // tick value, contract size va valyuta konvertatsiyasini o'z ichiga oladi
tekshiruv  = |entry − SL| / TickSize × TickValueLoss                 // mustaqil cross-check, jurnalga yoziladi
lots       = floor(riskMoney / lossPerLot / VolumeStep) × VolumeStep
lots < VolumeMin  → SAVDO YO'Q (yuqoriga yaxlitlanmaydi, aks holda risk oshib ketadi)
lots > VolumeMax  → VolumeMax
margin > 50% FreeMargin → SAVDO YO'Q
```

## Nomzod qoidalar (hali kodda emas)
- Bir instrumentda ketma-ket 2 ta zarardan keyin shu kun shu instrumentda to'xtash (manba: ai.flow_lab #3 posti; g'oya sifatida olindi, natija da'vosi rad etilgan).
- Bayram kunlari (28.12 UK, 01.01 deyarli hamma bozor) yupqa likvidlikda spread chegarasini 30% ga qisqartirish.
