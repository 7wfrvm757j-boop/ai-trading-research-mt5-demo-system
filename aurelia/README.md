# AURELIA: 12 agent, Claude va MT5 demo robot

Faqat XAUUSD, faqat DEMO. Hozirgi holat: **NO TRADE**, chunki hech bir strategiya hamma sinovdan o'tmagan.

```
MT5 (TAI_Bridge, faqat o'qiydi) → bitta muzlatilgan snapshot → 12 agent → Claude (mustaqil qaror)
   → darvoza (hamma shart) → command.txt (SHA-256) → AURELIA_Robot (hammasini qayta tekshiradi) → demo order yoki RAD
```

| Ish | Buyruq |
|---|---|
| MT5'ni robot bilan ochish | `terminal64.exe /config:"...\tester\live_aurelia.ini"` |
| Panel (http://127.0.0.1:8788) | `powershell -ExecutionPolicy Bypass -File aurelia\start_aurelia.ps1` |
| Claude uchun holat va xom hisob | `node claude_check.mjs` |
| Claude qarorini topshirish | `node chief.mjs decide <fayl.json>` |
| Testlar | `M1_DIR=<m1_real.csv va research.json papkasi> node --test test/aurelia.test.mjs` |
| Jonli aloqa tekshiruvi (order ochmaydi) | `node test/live_check.mjs` |
| Robot sinovi, 59 band | MT5 yopiq holda `mt5/selftest.ini` |
| Butun zanjir sinovi | `node test/chain.mjs <m1 papkasi> <Common\Files\AURELIA\bot_chain>`, keyin `mt5/chain.ini` |

**Agentlar** til modeli emas, hisoblovchi modullar. Har biri bir xil snapshot ID bilan xulosa, dalil va sabab beradi.

**Claude** qarorni `claude/decision.json` orqali beradi. Hozir qo'lda rejim: qaror Claude Code sessiyasida yoziladi va 5 daqiqa kuchda turadi. Qaror bo'lmasa NO TRADE. Claude savdoni to'xtata oladi, lekin qulflarni ocholmaydi va sinovdan o'tgan narxlarni o'zgartira olmaydi. Avtomatik chaqiruv (`claude.mode = "cli"`) yozilgan, faqat soxta javob bilan sinalgan, o'chiq.

**Strategiyaga ruxsat** ikki joyda alohida: `data/strategy_tests.json` + `research.json` (hamma shart bajarilishi kerak) va robotdagi `InpAllowed` (hozir bo'sh). Ikkalasi bo'lmasa order ochilmaydi.

**Risk chegaralari:** bir savdoga 0.5% va 25 $ dan kichigi, lot ≤ 0.10, kunlik zarar 15 $ (yangi savdoning riski ham shu qoldiqqa sig'ishi kerak), +40 $ dan keyin yangi savdo yo'q, ketma-ket 2 zarardan keyin to'xtash, hisobda jami 1 ta savdo, spred ≤ 0.50 $, SL majburiy, 22:45 server vaqtida yopish, eng ko'pi 8 soat. Bularni panel ham, robot ham alohida tekshiradi.

**Kunlik jurnal:** `data/journal/<sana>.md`, har daqiqada yangilanadi. SWEEP va MOMENTUM alohida kuzatiladi (simulyatsiya, 0.01 lot, order yuborilmaydi).

**Kill Switch** `AURELIA\bot\KILL` faylini yozadi: yangi order yo'q, kutilayotgan o'z orderi o'chadi, ochiq savdo SL bilan qoladi. Umumiy `AURELIA\KILL` fayli ham robotni to'xtatadi.

Eski `terminal/` va `TAI_XAU_Multi` o'zgartirilmagan.

## DEMO tajriba rejimi (standart holatda o'chiq)

Sinovdan to'liq o'tmagan SWEEP'ni (4/8; 2026-12-29 kechqurun egasi RETEST va VOLBRK'ni olib tashladi) faqat demo hisobda, egasining yozma ruxsati bilan, bir kunga ochadi. Ikki alohida qulf bor, ikkalasi ochilmasa order bo'lmaydi:

1. Tizim: `node experiment.mjs on --egasi-ruxsat-berdi` (21:00 server vaqtida o'zi tugaydi), `off`, `status`.
2. Robot: MT5 `tester\live_experiment.ini` bilan ochiladi (`InpAllowed=SWEEP`). Bu qulf o'zi yopilmaydi: kun oxirida MT5 yana `live_aurelia.ini` bilan ochiladi.

Agentlar, Claude, Risk Manager, kunlik chegaralar, Kill Switch va robotning o'z tekshiruvlari o'zgarmaydi. Rejim yoqilganda Claude Code o'zi chaqiriladi, faqat boshqa to'siq qolmaganda.

- `test/live_order.mjs`: bitta 0.01 lotli texnik demo order (SL va TP 3 $ dan), `live_technical.ini` bilan. Ruxsatsiz ishlamaydi.
- `test/claude_live.mjs`: haqiqiy Claude chaqiruvi, order ochmaydi.

2026-12-29 tekshiruvi: 6 ta o'tgan holatda haqiqiy Claude 33.6–46.1 soniyada javob berdi: 2 ta SELL, 4 ta NO TRADE (bitta holat ikki marta so'ralgan). U uchta xato topdi (holatdagi lot, limit order masofasi, o'tkazib yuborilgan likvidlik), uchalasi tuzatildi. Hozirgi chegaralar bilan 12 haftalik zanjirda 63 setupdan 16 ta buyruq chiqadi, Claude'ning rad etishlarisiz.

### M5 Momentum Scanner (alohida istisno)

`lib/momentum.mjs`: 1000–2000 punktlik (10–20 $) M5 impuls, ATR, sham tanasi, tik hajm va spred filtri, keyin qaytish, retest yoki davomiylik tasdig'i. BUY va SELL bitta kod. Panelda va jurnalda har bir impuls, rad etilgan harakat va signal sababi bilan yoziladi.

Sinov natijasi **3/8** (`../backtests/2026-12-29_momentum_5m_8_gates.md`), shuning uchun standart holatda faqat kuzatadi. Order uchun ikkala qulfda alohida istisno kerak:

1. Tizim: `node experiment.mjs on --egasi-ruxsat-berdi --momentum-istisnosi`
2. Robot: `tester\live_experiment_momentum.ini` (`InpAllowed=SWEEP,MOMENTUM`)

Bu so'zsiz `on` faqat SWEEP'ni ochadi.

### DEMO tajribasi (1–2 kun)

- Yoqish (faqat egasining yozma ruxsati bilan): `node experiment.mjs on --egasi-ruxsat-berdi --kun=2`, keyin MT5 `tester\live_experiment.ini` bilan. Ko'pi bilan 2 kun. Kunlik chegaralar har kuni alohida hisoblanadi.
- Har bir agentning holati, qarori, sababi va hisoblash vaqti: `data/log/<sana>.jsonl`.
- Hisobot: `node report.mjs`. Faqat MT5 bitimlari va jonli logdan olinadi, simulyatsiya kirmaydi. Savdolar, BUY/SELL, strategiyalar, spred, komissiya, slippage, pasayish, 12 agent sifati va buzilgan qoidalar.
