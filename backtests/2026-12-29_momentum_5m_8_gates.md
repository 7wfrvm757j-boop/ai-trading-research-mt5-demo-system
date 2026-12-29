# M5 Momentum (1000–2000 punkt impuls + tasdiq): 8 shartli sinov, 2026-12-29

**Natija: 3/8. Sinovdan o'tmadi.** Faqat kuzatuvda ishlaydi, order uchun alohida DEMO istisnosi kerak.

## Qoida (birinchi sinovdan oldin yozilgan, commit `fdb576b`, keyin o'zgartirilmagan)
- 2–6 ta M5 shamda 10–20 $ (1000–2000 punkt) harakat, BUY va SELL bir xil kod.
- Filtrlar: harakat ≥ 2x yoki 3x M5 ATR, tana ≥ 55%, tik hajm ≥ 48 sham o'rtachasining 1.3 barobari, spred ≤ 0.50 $.
- Tasdiq (alohida sinalgan): qaytish 25–61.8% va M5 burilishi; buzilgan daraja retesti; kamida 3 sham turgach davomiylik.
- 61.8% dan ko'p qaytsa, 1 soat o'tsa, 2000 punktdan oshsa yoki qarshi impuls chiqsa, bekor. Narx tasdiqdan uzoqlashgan bo'lsa, NO TRADE.
- SL qaytish chekkasidan 0.2 ATR narida, TP 1R / 1.5R / 2R. Jami 36 to'plam, tanlov faqat TRAIN da.

## Ma'lumot
MT5 (MetaQuotes-Demo), 2023-06-01…2026-12-25, 1.25 mln daqiqa. Hajm MT5'ning o'z M5 shamlaridan (`TAI_DumpM5`), jonli shamlar bilan 337/337 bir xil. Bu tik hajmi, birja hajmi emas. 250 786 shamdan 50 tasida hajm yo'q.

## Natija: tanlangan to'plam qaytish, K=2, 1.5R, H1 trend bilan

| Davr | Savdo | Yutuq | PF | O'rtacha |
|---|---|---|---|---|
| TRAIN | 54 | 52% | 1.60 | +0.286R |
| VALID | 24 | 46% | 1.23 | +0.119R |
| OOS (2025-12…2026-12) | 17 | 41% | 1.01 | +0.007R |
| Walk-forward | 78 | 55% | 1.69 | +0.314R |
| OOS, 2x xarajat | 17 | 41% | 0.98 | −0.015R |

- O'tdi: TRAIN > 0, VALID > 0, walk-forward > 0.
- O'tmadi: OOS PF ≥ 1.10 (1.01, savdo ham 30 tadan kam), parametr barqarorligi (19/36 = 53%, kerak 60%), qo'shimcha xarajat, Monte Carlo (zarar ehtimoli 31%), 2x xarajat.
- 0.01 lotda jami +85 $ 3.5 yilda, 95 savdo. OOS da +4 $.
- MT5 real tikda alohida qayta o'ynatilmagan.

## Chastota
To'liq zanjirda (12 agent, Risk Manager, Claude o'rnida sun'iy tasdiq, 2957 $ balans, bugungi chegaralar) 2026-10-01…12-23 da MT5 narxlari bilan uchala strategiya 66 setup berdi va 16 buyruq chiqdi: 14 RETEST, 1 VOLBRK, 1 MOMENTUM. MT5 testerida (real tik) 15 tasi buyruqqa aynan mos bajarildi, 1 tasi spred 0.59 $ uchun rad etildi. MOMENTUM savdosi: SELL 0.02 lot, TP, +17.92 $. Bitta savdo hech narsani isbotlamaydi.
