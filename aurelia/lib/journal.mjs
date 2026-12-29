// The day's journal as a readable file, rewritten once a minute: data/journal/<server date>.md. Counts minutes without live data.
import fs from 'node:fs'; import path from 'node:path';
const p2 = x => x === null || x === undefined ? '–' : (+x).toFixed(2), hm = t => new Date((t + 3 * 3600) * 1000).toISOString().slice(11, 16);   // server time + 3 h = Tashkent
export function render(st, day, watch, rows, cfg, off) {
  const R = st.risk || {}, start = st.time - st.time % 86400, mine = rows.filter(r => r.t >= start && r.by === 'AURELIA'), other = rows.filter(r => r.t >= start && r.by !== 'AURELIA'), sum = a => a.reduce((x, r) => x + r.usd, 0), book = [...watch.book.s.closed, ...watch.book.s.open].filter(o => o.made >= start);
  return ['# AURELIA kunlik jurnal, ' + day.date, '', `Yangilandi ${hm(st.time)} (Toshkent). Kuzatuv boshlangan vaqt ${hm(day.startAt)}. Hisob: DEMO.`, '',
    '## Demo hisob (haqiqiy)', '', `- Boshlang'ich balans ${p2(day.startBalance)} $, hozir balans ${p2(st.account.balance)} $, equity ${p2(st.account.equity)} $`, `- AURELIA savdolari: ${mine.length} ta, foydada ${mine.filter(r => r.usd > 0).length}, natija ${p2(sum(mine))} $`, `- Boshqa savdolar (qo'lda yoki eski robot): ${other.length} ta, natija ${p2(sum(other))} $`, `- Drawdown ${p2(day.dd)} $`, `- Risk: zarar chegarasi ${p2(cfg.dailyLossUsd)} $, yana yo'qotish mumkin ${p2(R.left)} $, ketma-ket zarar ${R.streak ?? '–'} / ${cfg.maxLossStreak}, maqsad ${p2(cfg.dailyGoalUsd)} $`, `- Hozirgi qaror: ${st.final.action}${st.final.reasons.length ? ' (' + st.final.reasons.map(r => r.why).join('; ') + ')' : ''}`, `- Jonli ma'lumotsiz vaqt: ${Math.round(off / 60)} daqiqa`, '',
    ...(mine.length ? ['| Yopildi | Savdo | Ochilish | Yopilish | Natija |', '|---|---|---|---|---|', ...mine.map(r => `| ${hm(r.t)} | ${r.side} ${r.lots} | ${p2(r.open)} | ${p2(r.close)} | ${p2(r.usd)} $ |`), ''] : []),
    '## Strategiya kuzatuvi (simulyatsiya, 0.01 lot, order ochilmagan)', '', '| Strategiya | Signal | Yopildi | Foydali | Natija | Drawdown |', '|---|---|---|---|---|---|', ...watch.summary(st.time).map(w => `| ${w.id} | ${w.signals} | ${w.closed} | ${w.win} | ${p2(w.usd)} $ | ${p2(w.dd)} $ |`), '',
    ...(book.length ? ['| Signal | Strategiya | Yo\'nalish | Entry | SL | TP | Holat | Natija | To\'sgan qoida |', '|---|---|---|---|---|---|---|---|---|', ...book.map(o => `| ${hm(o.made)} | ${o.strategy} | ${o.dir > 0 ? 'BUY' : 'SELL'} | ${p2(o.fill ?? o.entry)} | ${p2(o.sl)} | ${p2(o.tp)} | ${o.state}${o.how ? ' ' + o.how : ''} | ${p2(o.usd)} | ${o.blocked.join(', ') || '–'} |`), ''] : [])].join('\n');
}
export class Journal {
  constructor(dir) { this.dir = path.join(dir, 'journal'); fs.mkdirSync(this.dir, { recursive: true }); this.meta = path.join(this.dir, 'gap.json'); try { this.g = JSON.parse(fs.readFileSync(this.meta, 'utf8')); } catch { this.g = null; } this.at = 0; }
  step(st, day, watch, rows, cfg) {
    if (!st.live || !st.connected || !day || !st.account) return; const t = st.time; if (this.g?.date !== day.date) this.g = { date: day.date, last: t, off: 0 };
    if (t - this.g.last > 60) this.g.off += t - this.g.last; this.g.last = t; if (st.now - this.at < 60000) return; this.at = st.now;
    fs.writeFileSync(this.meta, JSON.stringify(this.g)); const f = path.join(this.dir, day.date + '.md'); fs.writeFileSync(f + '.tmp', render(st, day, watch, rows, cfg, this.g.off)); fs.renameSync(f + '.tmp', f);
  }
}
