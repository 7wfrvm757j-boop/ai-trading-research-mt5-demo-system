// Follows each watched strategy separately on live prices with 0.01 lot, one simulated trade at a time, whatever the other rules say. Sends no order.
import path from 'node:path'; import fs from 'node:fs'; import { Paper } from './paper.mjs';
const r2 = x => Math.round(x * 100) / 100;
export class Watch {
  constructor(dir, ids) { this.ids = ids; this.book = new Paper(path.join(dir, 'watch.json'), 0); this.dayFile = path.join(dir, 'day.json'); try { this.day = JSON.parse(fs.readFileSync(this.dayFile, 'utf8')); } catch { this.day = null; } }
  step(s, R, C) {
    if (!s.ok || !s.connected) return []; const ev = [], dir = d => d > 0 ? 'BUY' : 'SELL';
    for (const c of R.strategy.data?.candidates || []) if (this.ids.includes(c.strategy) && !this.book.s.open.some(o => o.strategy === c.strategy)) {
      const against = c.dir > 0 ? C.sell : C.buy, blocked = [...C.blocks.filter(b => b.agent !== 'Strategy Analyst').map(b => b.agent), ...against.map(a => a + ' qarshi')], o = this.book.add({ ...c, key: c.id, dist: Math.abs(c.entry - c.sl), expires: c.expiry }, 'shadow', 0.01, blocked); if (o) ev.push(`Kuzatuv ${c.strategy}: ${dir(c.dir)} ${c.entry} SL ${c.sl} TP ${c.tp}${blocked.length ? `, to'sgan: ${blocked.join(', ')}` : ", boshqa qoidalar to'smagan"}`); }
    if (s.tickAge <= 15) for (const e of this.book.step(s.bars.M1, { bid: s.bid, ask: s.ask, t: s.time }, s.ask - s.bid)) ev.push(`Kuzatuv ${e.o.strategy}: ${e.type === 'opened' ? `ochildi ${e.o.fill}` : e.type === 'expired' ? 'ochilmadi, muddati tugadi' : `yopildi ${e.o.exit} (${e.o.how}), ${e.o.usd > 0 ? '+' : ''}${e.o.usd} $, simulyatsiya`}`);
    return ev;
  }
  account(s) {                                              // balance at the start of the day, equity peak and drawdown of the day
    if (!s.ok || !s.connected) return this.day; const date = new Date(s.time * 1000).toISOString().slice(0, 10), eq = s.account.equity; if (this.day?.date !== date) this.day = { date, startAt: s.time, startBalance: s.account.balance, startEquity: eq, peak: eq, dd: 0 };
    const d = this.day, was = d.peak + '|' + d.dd; d.peak = Math.max(d.peak, eq); d.dd = r2(Math.max(d.dd, d.peak - eq)); if (was !== d.peak + '|' + d.dd || !fs.existsSync(this.dayFile)) fs.writeFileSync(this.dayFile, JSON.stringify(d)); return d;
  }
  summary(time) {
    const day = time - time % 86400; return this.ids.map(id => { const all = [...this.book.s.closed, ...this.book.s.open].filter(o => o.strategy === id && o.made >= day), cl = all.filter(o => o.state === 'CLOSED'), sum = a => r2(a.reduce((x, o) => x + o.usd, 0)); let eq = 0, pk = 0, dd = 0; for (const o of cl) { eq += o.usd; pk = Math.max(pk, eq); dd = Math.max(dd, pk - eq); }
      return { id, signals: all.length, open: all.filter(o => o.state === 'OPEN').length, pending: all.filter(o => o.state === 'PENDING').length, expired: all.filter(o => o.state === 'EXPIRED').length, closed: cl.length, win: cl.filter(o => o.usd > 0).length, usd: sum(cl), dd: r2(dd), clean: all.filter(o => !o.blocked.length).length, cleanUsd: sum(cl.filter(o => !o.blocked.length)) }; });
  }
}
