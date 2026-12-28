# Instagram manbalari tahlili — 2026-12-27

**Usul:** har bir post `instagram.com/p/<kod>/embed/captioned/` sahifasi headless Chromium (Playwright) orqali ochildi va sahifadagi matn o‘qildi.

**Nima tasdiqlangan:** muallif, layklar soni va **caption (tavsif) matni**.

**Nima tasdiqlanmagan:**
- **Videoning o‘zi ko‘rilmadi.** Video fayllar `*.cdninstagram.com` serverida, u esa bu muhit tarmog‘ida bloklangan.
- Ovoz/subtitr transkripti ham olinmadi.
- Videodagi grafik va chizmalar ham ko‘rilmadi.

Shuning uchun **"video ko‘rildi" deb da’vo qilinmaydi**. Quyidagi strategiyalar faqat caption matniga asoslangan.

**Profil sahifalari** (#2 fortresscharts, #7 ai.flow_lab) HTTP 429 (rate limit) qaytardi, bio o‘qilmadi. Ammo shu mualliflarning postlari (#1, #3) o‘qildi.

## Jadval

| # | Havola | Muallif | Holat | Turi | Strategiya bormi? |
|---|---|---|---|---|---|
| 1 | reel/DhIs8f_oZ82 | fortresscharts | caption o‘qildi | Mahsulot reklamasi ("free chart, liquidation heatmap, footprint, AI") | Yo‘q |
| 2 | fortresscharts (profil) | — | HTTP 429, o‘qilmadi | Profil | — |
| 3 | reel/Dghnl-iONQq | ai.flow_lab | caption o‘qildi | "$150 → $2,640 overnight" GrokBot, memecoin | **Rad etildi** (pastga qarang) |
| 4 | reel/DhPw6otIt9A | tasawur.ai | caption o‘qildi | Faqat "Tasawur Ai 2.0" | Yo‘q (ma’lumot yo‘q) |
| 5 | reel/DhTFDwDN7K3 | tradingversehub | caption o‘qildi | Claude ↔ MT5 MCP ulash: 3 qadam | Yo‘q (texnik qo‘llanma) — rasmiy hujjatga mos |
| 6 | reel/DhS4BhHgtc8 | luxalgo | caption o‘qildi | Vela Charts / Quant reklamasi | Yo‘q |
| 7 | ai.flow_lab (profil) | — | HTTP 429, o‘qilmadi | Profil | — |
| 8 | reel/DhS_aKytGHt | mamurjon_mt | caption o‘qildi | Faqat "Volume profile haqida" | Mazmuni videoda — **tasdiqlanmadi** |
| 9 | p/DhYf3EZSyIy | tradewitherror | caption o‘qildi | "2027 XAUUSD High-Impact News Calendar" (rasm) | Yo‘q. Rasm ko‘rilmadi; rasmiy kalendar ishlatiladi |
| 10 | reel/DhcLjl7KcNi | propfirmalar_ | caption o‘qildi | **CRT (Candle Range Theory)** — aniq qoidalar | **Ha → S03** |
| 11 | reel/Dhahxd6BCe9 | ________jmw | caption o‘qildi | **Sweep + BOS + FVG + Fib** — 4 shart | **Ha → S04** (muallif indikator sotadi) |
| 12 | reel/DhXUffEKNvP | rrracademy.uz | caption o‘qildi | **Top-down: D1 PDH/PDL → H4 range → M15 order block** | **Ha → S05** (TP berilmagan) |
| 13 | reel/Dgx4YJfKZZD | luxalgo | caption o‘qildi | Vela Charts reklamasi | Yo‘q |
| 14 | reel/Dhcd236tVPe | tradingversehub | caption o‘qildi | Claude MT5’da: EMA200, EMA50, RSI, S/R, struktura, entry/SL/TP; "Sell’ni o‘zim bosdim", demo | **Ish jarayoni → S01** (qoidalarni biz aniqladik) |
| 15 | reel/DhVfDd7KEol | luxalgo | caption o‘qildi | GPT vs Claude "bir grafikda" reklamasi | Yo‘q |

Takroriy mualliflar (luxalgo ×3, tradingversehub ×2) alohida strategiya deb hisoblanmadi.

## Ajratilgan qoidalar (caption’dan so‘zma-so‘z)

### #10 CRT — propfirmalar_ → `strategies/S03_CRT.md`
> 1-sham: diapazon, tepasi va pasti. 2-sham: pastini teshadi, lekin ichkarida yopiladi. 3-sham: ko‘pincha tepaga yuradi. Kirish: 2-sham yopilgandan keyin. Stop: 2-sham dumining ostida. Maqsad: 1-shamning tepasi. 2-sham diapazondan tashqarida yopilsa, savdo yo‘q. Sotuvda teskari. "Avval tarixda kamida 30 ta misol topib, o‘zingiz tekshiring."

- **Timeframe** ko‘rsatilmagan (#xauusd heshtegi bor). Biz H4 va D1’da sinadik.
- Muallifning o‘zi tekshirishni tavsiya qilgani ijobiy.

### #11 Sweep/BOS/FVG/Fib — ________jmw → `strategies/S04_Sweep_BOS_FVG_Fib.md`
> Sweep: low wick bilan olinadi, close bilan emas. BOS: sham oxirgi high’dan yuqorida yopiladi. FVG: narx yuqoriga ketayotganda gap qoldiradi. Fib: narx golden pocket’ga qaytadi.

- TP, SL va timeframe aytilmagan.
- **Qizil bayroq:** post pullik indikator sotish uchun ("25% off").

### #12 Top-down — rrracademy.uz → `strategies/S05_PDHL_Sweep_OB.md`
> 1 kunlik: oldingi kun max/min. Narx shu darajalardan birini olishini kuting. 4 soatlik: diapazon, narx qayerdan qaytgani. 15 daqiqalik: order blok — kirish shu yerda, stop uning ostida. Avval katta TF, keyin kichigi.

- TP aytilmagan.
- "Order block" ta’rifi berilmagan; biz standart ta’rifni oldik.

### #14 EMA/RSI ish jarayoni — tradingversehub → `strategies/S01_EMA_RSI_Pullback.md`
- Aniq entry qoidasi yo‘q. Bu "Claude bilan grafik tayyorlash" namoyishi.
- Algoritmik variantni o‘zimiz aniqladik va bu hujjatda alohida belgilangan.

### #3 GrokBot — ai.flow_lab → **RAD ETILDI**
Sabablar:
1. "$150 → $2,640 overnight" (+1660% bir kechada) — tasdiqlanmagan uchinchi tomon da’vosi. Postning o‘zi ham "not independently verified" deydi.
2. Pump.fun memecoin’lar — likvidligi past, manipulyatsiya xavfi yuqori. MT5 instrumentlari emas.
3. Lead-magnet ("Comment FLOORS").
4. Backtest yoki savdo jurnali yo‘q.

Foydali g‘oya risk qoidasi sifatida olindi: **"bir instrumentda ketma-ket 2 ta zarardan keyin to‘xtash"**. U `risk_management/RISK_POLICY.md` ga nomzod sifatida qo‘shildi.

## Fraud / ishonchlilik tekshiruvi (umumiy)

- 15 havoladan 7 tasi mahsulot yoki xizmat reklamasi.
- Birorta postda backtest natijasi, savdolar soni yoki drawdown ko‘rsatilmagan.
- Faqat 3 ta postda algoritmik qoidalar bor (#10, #11, #12).
