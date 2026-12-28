// Measured frequencies used by the live agents instead of invented probabilities.
import { impulseState } from '../lib/strategies.mjs';
const bucket = usd => usd < 10 ? 'under 1000 points' : usd < 20 ? '1000-2000 points' : 'over 2000 points';
const add = (o, k, ok) => { const q = o[k] || (o[k] = { n: 0, yes: 0 }); q.n++; if (ok) q.yes++; };
const wilson = q => { const z = 1.96, p = q.yes / q.n, d = 1 + z * z / q.n, c = p + z * z / 2 / q.n, h = z * Math.sqrt(p * (1 - p) / q.n + z * z / 4 / q.n / q.n); return { ...q, p, lo: (c - h) / d, hi: (c + h) / d }; };
export function baseRates(ctx, m1, map) {
  // impulse: does price go 50% of the move further before it gives 50% of the move back (a coin would say 50%)?
  const cont = {}, pull = {}, contYear = {}, last = m1.t[m1.n - 1] - 365 * 86400;
  for (let i = 300; i < ctx.m5.n; i++) {
    const m = impulseState(ctx, i, 2.5); if (!m.fresh) continue; const len = Math.abs(m.to - m.from), k = map[i], px = ctx.m5.c[i], b = bucket(len); let a = 0, pb = false;
    for (let x = k; x < m1.n && m1.t[x] < ctx.m5.t[i] + 300 + 4 * 3600; x++) {
      const fav = m.dir > 0 ? m1.h[x] : m1.l[x], adv = m.dir > 0 ? m1.l[x] : m1.h[x];
      if (!pb && (m.to - adv) * m.dir >= 0.382 * len) pb = true;
      if (!a && (px - adv) * m.dir >= 0.5 * len) a = -1; if (!a && (fav - px) * m.dir >= 0.5 * len) a = 1; if (a && pb) break;
    }
    if (a) { add(cont, b, a > 0); add(cont, 'all', a > 0); if (ctx.m5.t[i] >= last) { add(contYear, b, a > 0); add(contYear, 'all', a > 0); } } add(pull, b, pb); add(pull, 'all', pb);
  }
  // breakout: M15 closes outside the last 2 hours; "fake" = an M15 close back inside within the next hour
  // only from 2025-12-01: before that the export has four ticks a minute, so tick volume means nothing
  const fake = {}, b = ctx.m15, real = Date.UTC(2025, 11, 1) / 1000;
  for (let j = 30; j < b.n - 5; j++) {
    if (b.t[j - 20] < real) continue; let hi = -1e9, lo = 1e9, v = 0; for (let k = j - 8; k < j; k++) { hi = Math.max(hi, b.h[k]); lo = Math.min(lo, b.l[k]); } for (let k = j - 20; k < j; k++) v += b.v[k] / 20;
    const d = b.c[j] > hi ? 1 : b.c[j] < lo ? -1 : 0, s = b.t[j] % 86400; if (!d || s < 10800 || s > 75600) continue; let f = false; for (let k = j + 1; k <= j + 4; k++) if (d > 0 ? b.c[k] < hi : b.c[k] > lo) f = true;
    const r = b.v[j] / v, key = r < 1 ? 'volume below average' : r < 1.5 ? 'volume 1-1.5x' : 'volume over 1.5x'; add(fake, key, f); add(fake, 'all', f);
  }
  const W = o => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, wilson(v)])); return { impulseContinues: W(cont), impulseContinuesLastYear: W(contYear), impulsePullsBack: W(pull), breakoutFake: W(fake) };
}
export const ratesText = r => '\nMeasured base rates\n' + Object.entries(r).map(([k, o]) => `  ${k}: ` + Object.entries(o).map(([a, q]) => `${a} ${(q.p * 100).toFixed(0)}% (${(q.lo * 100).toFixed(0)}-${(q.hi * 100).toFixed(0)}, n=${q.n})`).join('; ')).join('\n');
