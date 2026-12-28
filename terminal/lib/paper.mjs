// Simulated trades on live MT5 prices. kind "paper" counts in the simulated equity; kind "shadow" only shows what a blocked signal would have done.
import fs from 'node:fs'; import path from 'node:path'; import { COST, MAXHOLD, FLAT } from './sim.mjs';
const r2 = x => Math.round(x * 100) / 100;
export class Paper {
  constructor(file, start) { this.file = file; try { this.s = JSON.parse(fs.readFileSync(file, 'utf8')); } catch { this.s = { start, balance: start, open: [], closed: [], seen: [], curve: [[0, start]] }; } }
  save() { fs.mkdirSync(path.dirname(this.file), { recursive: true }); fs.writeFileSync(this.file + '.tmp', JSON.stringify(this.s)); fs.renameSync(this.file + '.tmp', this.file); }
  add(c, kind, lots, blocked) {
    if (this.s.seen.includes(c.key + kind)) return null; this.s.seen.push(c.key + kind); if (this.s.seen.length > 500) this.s.seen.shift();
    const o = { id: c.id, key: c.key, strategy: c.strategy, kind, dir: c.dir, type: c.type, entry: c.entry, sl: c.sl, tp: c.tp, dist: c.dist, lots, made: c.T, expires: c.expires, state: 'PENDING', blocked: blocked || [], from: 0 };
    this.s.open.push(o); this.save(); return o;
  }
  // m1: raw rows, tk: {bid, ask, t}; returns events
  step(m1, tk, spread) {
    const ev = [], S = this.s; let dirty = false;
    for (const o of [...S.open]) {
      const d = o.dir, close = (px, how, t) => {
        const gross = (px - o.fill) * d - COST.commission, usd = r2(gross * o.lots * 100); Object.assign(o, { state: 'CLOSED', exit: r2(px), how, closed: t, usd, r: r2(gross / o.dist) });
        S.open.splice(S.open.indexOf(o), 1); S.closed.push(o); if (S.closed.length > 1000) S.closed.shift();
        if (o.kind === 'paper') { S.balance = r2(S.balance + usd); S.curve.push([t, S.balance]); } ev.push({ type: 'closed', o }); dirty = true;
      };
      const probe = (lo, hi, t, bar) => {              // lo, hi: bid range
        if (o.state === 'PENDING') {
          if (t >= o.expires) { Object.assign(o, { state: 'EXPIRED', closed: t, usd: 0, r: 0, how: 'expired' }); S.open.splice(S.open.indexOf(o), 1); S.closed.push(o); ev.push({ type: 'expired', o }); dirty = true; return; }
          if (o.type === 'market') { if (bar) return; o.fill = r2((d > 0 ? tk.ask : tk.bid) + d * COST.slip); }
          else if (d > 0 ? lo + spread <= o.entry : hi >= o.entry) o.fill = o.entry; else return;
          o.state = 'OPEN'; o.opened = t; o.from = Math.floor(t / 60) * 60 + 60; ev.push({ type: 'opened', o }); dirty = true;
          if (bar && (d > 0 ? lo <= o.sl : hi + spread >= o.sl)) close(o.sl - d * COST.slip, 'sl', t); return;
        }
        if (bar && t < o.from) return;
        if (d > 0 ? lo <= o.sl : hi + spread >= o.sl) return close((bar ? o.sl : d > 0 ? Math.min(o.sl, lo) : Math.max(o.sl, hi + spread)) - d * COST.slip, 'sl', t);
        if (d > 0 ? hi >= o.tp : lo + spread <= o.tp) return close(o.tp, 'tp', t);
        if (t >= o.opened + MAXHOLD || t >= o.opened - o.opened % 86400 + FLAT) close(d > 0 ? tk.bid : tk.ask, 'time', t);
      };
      for (const b of m1) { if (o.state !== 'PENDING' && o.state !== 'OPEN') break; if (b[0] < o.made || b[0] <= (o.bar || 0) || b === m1[m1.length - 1]) continue; probe(b[3], b[2], b[0], true); o.bar = b[0]; }   // finished minutes, also those missed while offline
      if (o.state === 'PENDING' || o.state === 'OPEN') probe(tk.bid, tk.bid, tk.t, false);
      if (o.state === 'OPEN') o.float = r2((((d > 0 ? tk.bid : tk.ask) - o.fill) * d) * o.lots * 100);
    }
    if (dirty) this.save(); return ev;
  }
  get equity() { return r2(this.s.balance + this.s.open.reduce((a, o) => a + (o.kind === 'paper' && o.state === 'OPEN' ? o.float || 0 : 0), 0)); }
}
