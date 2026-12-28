# Xavfsizlik siyosati — v0.1 (2026-12-27)

## Taqiqlar
- Foydalanuvchining alohida, aniq roziligisiz real order yo'q, real hisobda avtomatik savdo yo'q, depozit/yechish yo'q, hisob sozlamalari o'zgartirilmaydi.
- Login, parol, MCP API token, MFA hech qachon chatga, loglarga, hujjatlarga yoki git'ga yozilmaydi.
- Noma'lum dastur, plagin yoki Skill o'rnatilmaydi. Antivirus va Windows himoyasiga tegilmaydi.
- Pullik kurslar yuklab olinmaydi.

## Hozirgi holat (2026-12-27 tekshiruvi)
- MT5 build 6416, server **MetaQuotes-Demo**, jurnal: `demo account - hedging mode`, `balance management has been disabled - demo account`.
- Login raqami bu hujjatlarga yozilmadi (loglardan o'qilganda niqoblandi).
- MCP terminal server faqat `127.0.0.1:22346` da tinglaydi (lokal); token'siz so'rovga 401 qaytaradi. Bu to'g'ri xatti-harakat.
- EA kodi real hisobni o'zi rad etadi (`TaiIsDemoOrTester`).

## MCP ulash qoidalari
- Token faqat foydalanuvchi kompyuterida, foydalanuvchi o'zi saqlaydi (`MCP_SETUP.md`). Claude token qiymatini o'qib chiqarmaydi, faqat so'rov sarlavhasiga o'zgaruvchi orqali qo'yadi.
- MT5 MCP'da savdo vositalari bor (`trade_send_market_order` va boshqalar). Ular **faqat demo hisobda**, foydalanuvchi tasdiqlagan reja bo'yicha ishlatiladi.
- Tavsiya: MT5 → Tools → Options → AI Assistant → **Trading = "Ask for confirmation"**. Shell (dangerous operations) = **o'chiq**.
- Agar MT5'da real hisobga o'tilsa, MCP savdo vositalari ishlatilmaydi — avval foydalanuvchidan alohida ruxsat so'raladi.
