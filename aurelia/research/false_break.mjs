// False breakout / liquidity sweep reversal on M5. RESEARCH ONLY: this file is not imported by the live system.
// Written on 2026-12-29 before the first run. The owner's example (SELL near 3622 on 2026-12-29) was known when the rule was written, so it is an illustration, never evidence.
//
// SELL (BUY is the same rule turned over):
//  1. Level = highest high of the N closed M5 bars before the breakout bar. The high is at least 3 bars old.
//  2. The breakout bar opens below the level and trades above it.
//  3. Within 3 bars (the breakout bar included) an M5 bar closes back below the level; it is the first one to do so.
//  4. The poke above the level is 0.1 ATR(M5) to 1 ATR(M15) deep: smaller is noise, larger is a real breakout.
//  5. rej = 1: that close is in the lower third of the range from the breakout bar on. rej = 0: not asked.
//  6. tr = 1: H1 structure trend points the same way as the trade. tr = 0: not asked.
//  Entry at the market on the next tick, stop 0.15 ATR(M5) beyond the extreme, target rr times the stop. One trade per level. Spread at most 0.50 $. Server hours 03:00-21:00.
import { h1Trend } from '../lib/strategies.mjs';
const cart = g => Object.entries(g).reduce((a, [k, v]) => a.flatMap(x => v.map(y => ({ ...x, [k]: y }))), [{}]);
export const FBRK = { id: 'FBRK', name: 'False breakout (M5)', grid: cart({ N: [24, 48, 96], rej: [0, 1], tr: [0, 1], rr: [1, 2, 3] }),
  evaluate(c, i, p) {
    if (i < p.N + 5 || c.i15[i] < 30) return null; const b = c.m5, a5 = c.a5[i], a15 = c.a15[c.i15[i]], out = [];
    side: for (const d of [-1, 1]) {
      const H = d < 0 ? b.h : b.l, up = x => -d * x;                       // up(x): larger means further beyond the level
      for (let s = i; s > i - 3; s--) {
        let k = s - p.N; for (let q = s - p.N; q < s; q++) if (up(H[q]) >= up(H[k])) k = q; if (k > s - 3) continue; const L = H[k];
        if (!(up(b.o[s]) < up(L) && up(H[s]) > up(L) && up(b.c[i]) < up(L))) continue; let first = true; for (let q = s; q < i; q++) if (up(b.c[q]) < up(L)) first = false; if (!first) continue;
        let ext = H[s], far = d < 0 ? b.l[s] : b.h[s]; for (let q = s; q <= i; q++) { if (up(H[q]) > up(ext)) ext = H[q]; const o = d < 0 ? b.l[q] : b.h[q]; if (up(o) < up(far)) far = o; }
        const deep = up(ext) - up(L); if (deep < 0.1 * a5 || deep > a15) continue; if (p.rej && up(b.c[i]) - up(far) > (up(ext) - up(far)) / 3) continue; if (p.tr && h1Trend(c, i, 'st') !== d) continue;
        out.push({ dir: d, type: 'market', sl: ext - d * 0.15 * a5, key: 'F' + d + b.t[k], level: L, why: [`${d < 0 ? 'tepa' : 'past'} ${L.toFixed(2)} teshildi (${ext.toFixed(2)})`, 'M5 shami qaytib ichkarida yopildi'] }); continue side;
      }
    } return out.length === 1 ? out[0] : null;                       // both sides at once: no trade
  } };
