// One frozen picture of the market. All twelve agents and Claude read the same one, identified by the MT5 server time and a hash of the prices.
import crypto from 'node:crypto'; import fs from 'node:fs'; import path from 'node:path'; import { SEC } from './verify.mjs';
export const TFS = ['M1', 'M5', 'M15', 'M30', 'H1', 'H4', 'D1'];
export class Reader {                                       // read-only access to the files that TAI_Bridge writes
  constructor(dir) { this.dir = dir; this.cache = {}; }
  json(name) {
    const f = path.join(this.dir, name); let st; try { st = fs.statSync(f); } catch { return null; }
    const c = this.cache[name]; if (c && c.m === st.mtimeMs && c.z === st.size) return c.v;
    try { const v = JSON.parse(fs.readFileSync(f, 'utf8')); this.cache[name] = { m: st.mtimeMs, z: st.size, v }; return v; } catch { return c ? c.v : null; }
  }
  get globalKill() { return fs.existsSync(path.join(this.dir, 'KILL')); }
}
const freeze = o => { if (o && typeof o === 'object' && !Object.isFrozen(o)) { Object.freeze(o); for (const k in o) freeze(o[k]); } return o; };
export function takeSnapshot(rd, nowMs = Date.now(), staleSec = 6) {
  const L = rd.json('live.json'), bars = {}, age = L ? nowMs / 1000 - L.gmt : null, fail = why => ({ ok: false, why, age, last: L?.tick?.ok ? { bid: L.tick.bid, ask: L.tick.ask, t: L.tick.time_msc / 1000 } : null });
  if (!L || !L.tick?.ok) return fail("MT5 ma'lumoti yo'q"); if (L.symbol?.name !== 'XAUUSD') return fail('instrument XAUUSD emas'); if (age > staleSec) return fail(`MT5 dan ${age < 120 ? Math.round(age) + ' soniyadan' : Math.round(age / 60) + ' daqiqadan'} beri yangi ma'lumot kelmayapti`);
  for (const t of TFS) { const b = rd.json(`bars_${t}.json`); if (!b?.bars?.length) return fail(`${t} shamlari yo'q`); bars[t] = b.bars; }
  const m5 = bars.M5.at(-1)[0]; for (const t of ['M15', 'M30', 'H1', 'H4']) if (bars[t].at(-1)[0] !== m5 - m5 % SEC[t]) return fail('shamlar hali moslashmagan');
  const time = L.server_time, sig = [time, L.tick.bid, L.tick.ask, ...TFS.map(t => bars[t].at(-1).join(','))].join('|');
  return freeze({ ok: true, id: `${time}-${crypto.createHash('sha256').update(sig).digest('hex').slice(0, 10)}`, time, gmt: L.gmt, age: nowMs / 1000 - L.gmt, bid: L.tick.bid, ask: L.tick.ask, tickTime: L.tick.time_msc / 1000, tickAge: time - L.tick.time_msc / 1000, connected: L.connected, simulated: !!L.simulated, symbol: L.symbol, account: L.account, positions: L.positions, orders: L.orders, bars, news: rd.json('news.json'), deals: rd.json('deals.json')?.deals || null });
}
