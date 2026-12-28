# TAI_XAU_Multi — videolardan olingan usullar tekshiruvi (2026-12-28)

Depozit 3000 USD, savdo riski ≤25 USD, bir vaqtda bitta pozitsiya. v0.30.

## Haqiqiy tick (Model 4), 2026-09-01…12-27, 15 USD da yopish, trend filtrisiz
| Usul | Savdo | Natija USD | PF | DD % |
|---|---|---|---|---|
| SWEEP (oldingi M5 robot kirishi, trend filtri bilan) | 121 | −346.38 | 0.73 | 13.3 |
| LONDON 15 daqiqa retest | 61 | −128.87 | 0.79 | 7.8 |
| NY 15 daqiqa retest | 54 | +13.96 | 1.03 | 2.2 |
| CRT M15 | 299 | −555.12 | 0.81 | 21.1 |
| PDHL kechagi cho'qqi/tub | 91 | +134.67 | 1.19 | 4.4 |
| NY + CRT + PDHL birga | 435 | −276.38 | 0.93 | 17.3 |

## Haqiqiy tick, 2025-12-01…2026-08-31
| Usul | Yopish | Savdo | Natija USD | PF | DD % |
|---|---|---|---|---|---|
| NY | 15 | 128 | −18.42 | 0.98 | 8.0 |
| NY | 30 | 128 | +50.84 | 1.05 | 9.1 |
| PDHL | 15 | 222 | −80.59 | 0.96 | 12.5 |
| PDHL | 30 | 203 | +64.99 | 1.03 | 10.4 |

## Xulosa
- M1 OHLC testi natijani oshirib ko'rsatgan: masalan CRT sentyabr–dekabrda M1 OHLC'da +164.87, haqiqiy tickda −555.12. Kichik foydada yopiladigan usullar uchun M1 OHLC'ga ishonib bo'lmaydi. v0.2 dagi "+558 USD" ham shu modelda olingan.
- Hech bir usulda isbotlangan ustunlik YO'Q. NY va PDHL nol atrofida.
- Usullar sentyabr–dekabr natijasini ko'rgandan keyin tanlandi, shuning uchun bu davr endi mustaqil tekshiruv emas.
- v0.31 (zarar bergan usullar <=0.02 lot, NY/PDHL <=25 USD risk), aniq demo sozlamasi, haqiqiy tick, 2026-09-01...12-27:
  - 20 USD da yopish: 520 savdo, -89.59 USD, PF 0.97, DD 8.0%
  - 30 USD da yopish: 503 savdo, +75.93 USD, PF 1.03, DD 6.2%
- v0.31 demo'da 16:20 server (19:20 Toshkent) dan ishlayapti, 20 USD da yopish bilan (foydalanuvchi tanlovi 10-20 USD).
- v0.41: grafikda jonli tahlil (savdo qoidalariga ta'sir qilmaydi) va bitta qoida tuzatishi: "kechagi kun" uchun bayram shamlari (10 kunlik o'rtacha diapazonning 30% idan kichik) o'tkazib yuboriladi. Haqiqiy tick, 2026-09-01...12-27: 20 USD da yopish 526 savdo, -94.83 USD, PF 0.96; 30 USD da 510 savdo, +53.41 USD, PF 1.02. Demo'da 16:37 server (19:37 Toshkent) dan.
