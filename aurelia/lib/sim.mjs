// Fills on one-minute data with the broker's own bid and ask. When a minute touches stop and target, the stop counts.
import { HOURS, finish } from './strategies.mjs';
export const COST = { slip: 0.05, commission: 0.06 };   // USD per ounce: slippage on market entry and on stops, commission per round trip
export const MAXHOLD = 480 * 60, FLAT = 22.75 * 3600;   // seconds; flat at 22:45, because the broker's gold session has ended at 23:00 since March 2026

// m1: {n,t,o,h,l,c,ah,al,sp}; ctx from prepare(); returns trades
export function backtest(ctx, m1, m5to1, strat, p, { from = 0, to = Infinity, cost = COST, extra = 0, exit = 'target' } = {}) {
  const out = [], seen = new Set(), m5 = ctx.m5; let free = 0;
  for (let i = 300; i < m5.n; i++) {
    const T = m5.t[i] + 300; if (T < from) continue; if (T >= to) break; if (T < free) continue;
    const s = T % 86400; if (s < HOURS[0] || s >= HOURS[1]) continue;
    const g = strat.evaluate(ctx, i, p); if (!g || seen.has(g.key)) continue;
    let k = m5to1[i]; if (k >= m1.n || m1.t[k] - T > 600) continue;
    const q = finish(ctx, i, g, p, { bid: m1.o[k], ask: m1.o[k] + m1.sp[k] }); if (!q) continue;
    seen.add(g.key); const d = q.dir; let entry = q.entry, open = -1;
    if (q.type === 'market') { entry += d * cost.slip; open = k; }
    else {
      const end = T + q.expiry * 60; let x = k;
      for (; x < m1.n && m1.t[x] < end; x++) if (d > 0 ? m1.al[x] <= entry : m1.h[x] >= entry) { open = x; break; }
      if (open < 0) { free = Math.min(end, x < m1.n ? m1.t[x] : end); continue; }
      if (d > 0 && m1.o[open] + m1.sp[open] < entry) entry = m1.o[open] + m1.sp[open]; else if (d < 0 && m1.o[open] > entry) entry = m1.o[open];
    }
    const dayEnd = m1.t[open] - m1.t[open] % 86400 + FLAT, lim = Math.min(m1.t[open] + MAXHOLD, dayEnd); let x = open, pnl = null, how = '', S = q.sl, best = entry, left = 1, got = 0; const lv = exit === 'thirds' && p.rr > 2 ? [entry + d * q.dist, entry + 2 * d * q.dist] : [];
    for (; x < m1.n; x++) {
      const first = x === open && q.type === 'limit', gapS = d > 0 ? m1.o[x] : m1.o[x] + m1.sp[x];
      if (m1.t[x] >= lim) { pnl = got + left * (gapS - entry) * d; how = 'time'; break; }
      if (d > 0 ? m1.l[x] <= S : m1.ah[x] >= S) { const e = first ? S : d > 0 ? Math.min(S, m1.o[x]) : Math.max(S, m1.o[x] + m1.sp[x]); pnl = got + left * ((e - entry) * d - cost.slip); how = S === q.sl ? 'sl' : 'moved stop'; break; }
      if (first) continue;                                                                          // the fill minute can only lose
      while (lv.length && (d > 0 ? m1.h[x] >= lv[0] : m1.al[x] <= lv[0])) { got += (lv.shift() - entry) * d / 3; left -= 1 / 3; }
      if (d > 0 ? m1.h[x] >= q.tp : m1.al[x] <= q.tp) { pnl = got + left * (q.tp - entry) * d; how = 'tp'; break; }
      if (exit === 'breakeven' || exit === 'trail') {                                                // moved stops act from the next minute on
        best = d > 0 ? Math.max(best, m1.h[x]) : Math.min(best, m1.al[x]); const run = (best - entry) * d;
        if (run >= q.dist) { const n = exit === 'trail' ? best - d * q.dist : entry; if ((n - S) * d > 0) S = n; }
      }
    }
    if (pnl === null) break;
    pnl -= cost.commission + extra; out.push({ t: m1.t[open], sig: T, dir: d, type: q.type, entry, sl: q.sl, tp: q.tp, expiry: q.expiry || 0, dist: q.dist, usd: pnl, r: pnl / q.dist, how, exit: m1.t[x], key: g.key });
    free = m1.t[x] + 60;
  }
  return out;
}
export function stats(tr) {
  const n = tr.length; if (!n) return { n: 0, win: 0, pf: 0, exp: 0, sum: 0, dd: 0, rec: 0, t: 0, usd: 0 };
  let g = 0, l = 0, w = 0, eq = 0, pk = 0, dd = 0, s2 = 0, usd = 0;
  for (const x of tr) { if (x.r > 0) { g += x.r; w++; } else l -= x.r; eq += x.r; s2 += x.r * x.r; usd += x.usd; pk = Math.max(pk, eq); dd = Math.max(dd, pk - eq); }
  const m = eq / n, sd = Math.sqrt(Math.max(1e-12, s2 / n - m * m));
  return { n, win: w / n, pf: l ? g / l : 99, exp: m, sum: eq, dd, rec: dd ? eq / dd : 0, t: m / sd * Math.sqrt(n), usd };
}
// block bootstrap of R results at a fixed risk per trade
export function monteCarlo(tr, { risk = 0.005, runs = 4000, block = 5, seed = 7, ruin = 0.2 } = {}) {
  if (tr.length < 20) return null; let s = seed; const rnd = () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296), n = tr.length, D = [], E = [];
  for (let k = 0; k < runs; k++) { let eq = 1, pk = 1, dd = 0; for (let i = 0; i < n; i += block) { const j = Math.floor(rnd() * n); for (let b = 0; b < block && i + b < n; b++) { eq *= 1 + risk * tr[(j + b) % n].r; pk = Math.max(pk, eq); dd = Math.max(dd, 1 - eq / pk); } } D.push(dd); E.push(eq - 1); }
  D.sort((a, b) => a - b); E.sort((a, b) => a - b); const q = (a, x) => a[Math.min(a.length - 1, Math.floor(x * a.length))];
  return { runs, risk, dd50: q(D, 0.5), dd95: q(D, 0.95), ruin: D.filter(x => x >= ruin).length / runs, lossProb: E.filter(x => x < 0).length / runs, ret5: q(E, 0.05), ret50: q(E, 0.5), ret95: q(E, 0.95) };
}
