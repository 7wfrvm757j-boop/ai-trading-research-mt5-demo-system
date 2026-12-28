// Reads the files that TAI_Bridge.mq5 writes. Read-only, except the KILL file and "check" requests (never "send").
import fs from 'node:fs'; import path from 'node:path';
export const TFS = ['M1', 'M5', 'M15', 'M30', 'H1', 'H4', 'D1'];
export class Bridge {
  constructor(dir) { this.dir = dir; this.cache = {}; this.last = {}; }
  json(name) {
    const f = path.join(this.dir, name); let st; try { st = fs.statSync(f); } catch { return null; }
    const c = this.cache[name]; if (c && c.m === st.mtimeMs && c.z === st.size) return c.v;
    try { const v = JSON.parse(fs.readFileSync(f, 'utf8')); this.cache[name] = { m: st.mtimeMs, z: st.size, v }; return v; } catch { return c ? c.v : null; }   // a file caught mid-replace: keep the last good one
  }
  read() {
    const live = this.json('live.json'), bars = {}; for (const t of TFS) { const b = this.json(`bars_${t}.json`); if (b?.bars?.length) bars[t] = b.bars; }
    return { live, bars, deals: this.json('deals.json')?.deals || null, news: this.json('news.json'), reply: this.json('reply.json') };
  }
  get killed() { return fs.existsSync(path.join(this.dir, 'KILL')); }
  kill(on) { const f = path.join(this.dir, 'KILL'); if (on) fs.writeFileSync(f, new Date().toISOString()); else fs.rmSync(f, { force: true }); }
  // asks the broker to validate an order; nothing is sent
  check(o) {
    const id = 'c' + Date.now(), f = path.join(this.dir, 'cmd.txt');
    fs.writeFileSync(f + '.tmp', [id, 'check', o.dir > 0 ? 'BUY' : 'SELL', o.type, o.entry.toFixed(2), o.sl.toFixed(2), o.tp.toFixed(2), o.lots.toFixed(2), Math.round(o.expires)].join(';')); fs.renameSync(f + '.tmp', f); return id;
  }
}
