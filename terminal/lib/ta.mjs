// Causal market analysis: every value at index i uses only bars that are closed at i.
export const TF = { M1: 60, M5: 300, M15: 900, M30: 1800, H1: 3600, H4: 14400, D1: 86400 };

export function makeBars(n) {
  const f = () => new Float64Array(n);
  return { n, t: f(), o: f(), h: f(), l: f(), c: f(), v: f(), sp: f() };
}
// rows: [time, open, high, low, close, tick_volume, spread_points, real_volume]
export function fromRows(rows) {
  const b = makeBars(rows.length); b.rv = 0;
  rows.forEach((r, i) => { b.t[i] = r[0]; b.o[i] = r[1]; b.h[i] = r[2]; b.l[i] = r[3]; b.c[i] = r[4]; b.v[i] = r[5]; b.sp[i] = (r[6] || 0) * 0.01; b.rv += r[7] || 0; });
  return b;
}
export function slice(b, from, to) {
  const o = { ...b, n: to - from };
  for (const k of ['t', 'o', 'h', 'l', 'c', 'v', 'sp']) o[k] = b[k].subarray(from, to);
  return o;
}
export function aggregate(m, sec) {
  let n = 0, last = -1;
  for (let i = 0; i < m.n; i++) { const k = Math.floor(m.t[i] / sec); if (k !== last) { n++; last = k; } }
  const b = makeBars(n); let j = -1; last = -1;
  for (let i = 0; i < m.n; i++) {
    const k = Math.floor(m.t[i] / sec);
    if (k !== last) { j++; last = k; b.t[j] = k * sec; b.o[j] = m.o[i]; b.h[j] = m.h[i]; b.l[j] = m.l[i]; b.sp[j] = m.sp[i]; }
    if (m.h[i] > b.h[j]) b.h[j] = m.h[i];
    if (m.l[i] < b.l[j]) b.l[j] = m.l[i];
    b.c[j] = m.c[i]; b.v[j] += m.v[i];
  }
  return b;
}
export function atr(b, len = 14) {
  const r = new Float64Array(b.n).fill(NaN); let s = 0; const tr = new Float64Array(b.n);
  for (let i = 0; i < b.n; i++) {
    const pc = i ? b.c[i - 1] : b.o[i];
    tr[i] = Math.max(b.h[i], pc) - Math.min(b.l[i], pc); s += tr[i];
    if (i >= len) s -= tr[i - len];
    if (i >= len - 1) r[i] = s / len;
  }
  return r;
}
export function ema(b, len) {
  const r = new Float64Array(b.n), a = 2 / (len + 1);
  for (let i = 0; i < b.n; i++) r[i] = i ? r[i - 1] + a * (b.c[i] - r[i - 1]) : b.c[0];
  return r;
}
// Swing pivots (k bars each side) and structure: trend, BOS (with trend), CHOCH (against it).
export function structure(b, k = 3) {
  const f = () => new Float64Array(b.n).fill(NaN), z = () => new Int32Array(b.n);
  const s = { k, sh: f(), sl: f(), psh: f(), psl: f(), shI: z().fill(-1), slI: z().fill(-1), trend: z(), ev: z(), lvl: f(), newH: z(), newL: z() };
  let sh = NaN, sl = NaN, psh = NaN, psl = NaN, hi = -1, li = -1, tr = 0, hb = true, lb = true;
  for (let i = 0; i < b.n; i++) {
    const p = i - k;
    if (p >= k) {
      let H = true, L = true;
      for (let j = p - k; j <= i; j++) { if (j === p) continue; if (b.h[j] > b.h[p] || (b.h[j] === b.h[p] && j < p)) H = false; if (b.l[j] < b.l[p] || (b.l[j] === b.l[p] && j < p)) L = false; }
      if (H) { psh = sh; sh = b.h[p]; hi = p; hb = false; s.newH[i] = 1; }
      if (L) { psl = sl; sl = b.l[p]; li = p; lb = false; s.newL[i] = 1; }
    }
    if (!hb && b.c[i] > sh) { s.ev[i] = tr === 1 ? 1 : 2; s.lvl[i] = sh; tr = 1; hb = true; }
    else if (!lb && b.c[i] < sl) { s.ev[i] = tr === -1 ? -1 : -2; s.lvl[i] = sl; tr = -1; lb = true; }
    s.sh[i] = sh; s.sl[i] = sl; s.psh[i] = psh; s.psl[i] = psl; s.shI[i] = hi; s.slI[i] = li; s.trend[i] = tr;
  }
  return s;
}
// index of the last bar of `hi` that is closed at time T, for increasing T
export function closedIndex(hi, sec, times, durLow) {
  const r = new Int32Array(times.length); let j = -1;
  for (let i = 0; i < times.length; i++) { const T = times[i] + durLow; while (j + 1 < hi.n && hi.t[j + 1] + sec <= T) j++; r[i] = j; }
  return r;
}

// ---- descriptive views for the live screen (last closed bar only) ----
export function fvgs(b, a, max = 6) {
  const out = [];
  for (let i = b.n - 1; i >= 2 && out.length < max && i > b.n - 160; i--) {
    const up = b.l[i] > b.h[i - 2], dn = b.h[i] < b.l[i - 2]; if (!up && !dn) continue;
    const top = up ? b.l[i] : b.l[i - 2], bot = up ? b.h[i - 2] : b.h[i]; if (top - bot < 0.25 * a[i]) continue;
    let fill = 0; for (let j = i + 1; j < b.n; j++) fill = Math.max(fill, up ? (top - b.l[j]) / (top - bot) : (b.h[j] - bot) / (top - bot));
    if (fill < 1) out.push({ dir: up ? 1 : -1, top, bot, t: b.t[i - 1], filled: Math.max(0, fill) });
  }
  return out;
}
export function orderBlocks(b, s, max = 4) {
  const out = [];
  for (let i = b.n - 1; i > 10 && out.length < max && i > b.n - 200; i--) {
    if (!s.ev[i]) continue; const d = Math.sign(s.ev[i]);
    let j = i - 1; while (j > i - 12 && j > 0 && Math.sign(b.c[j] - b.o[j]) !== -d) j--;
    if (Math.sign(b.c[j] - b.o[j]) !== -d) continue;
    let ok = true; for (let k = i + 1; k < b.n; k++) if (d > 0 ? b.c[k] < b.l[j] : b.c[k] > b.h[j]) { ok = false; break; }
    if (ok) out.push({ dir: d, top: b.h[j], bot: b.l[j], t: b.t[j], src: Math.abs(s.ev[i]) === 1 ? 'BOS' : 'CHOCH' });
  }
  return out;
}
export function levels(b, s, a, px, max = 6) {
  const p = []; for (let i = 0; i < b.n; i++) { if (s.newH[i]) p.push(b.h[i - s.k]); if (s.newL[i]) p.push(b.l[i - s.k]); }
  p.sort((x, y) => x - y); const g = [];
  for (const v of p) { const q = g[g.length - 1]; if (q && v - q.sum / q.n < 0.5 * a) { q.sum += v; q.n++; } else g.push({ sum: v, n: 1 }); }
  const z = g.filter(q => q.n >= 2).map(q => ({ price: q.sum / q.n, touches: q.n }));
  const up = z.filter(q => q.price > px).slice(0, max / 2), dn = z.filter(q => q.price <= px).slice(-max / 2);
  return [...dn, ...up];
}
export function sweeps(b, s, back = 48) {
  const out = [];
  for (let i = Math.max(1, b.n - back); i < b.n; i++) {
    const h = s.sh[i - 1], l = s.sl[i - 1];
    if (b.h[i] > h && b.c[i] < h) out.push({ dir: -1, level: h, t: b.t[i], extreme: b.h[i] });
    if (b.l[i] < l && b.c[i] > l) out.push({ dir: 1, level: l, t: b.t[i], extreme: b.l[i] });
  }
  return out;
}
export const r2 = x => Math.round(x * 100) / 100;
