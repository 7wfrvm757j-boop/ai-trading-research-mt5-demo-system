// One definition of every strategy, used by the backtest AND the live terminal.
// evaluate(ctx, i, p): i = index of the M5 bar that has just closed. Returns null or a signal.
import { TF, aggregate, atr, ema, structure, closedIndex } from './ta.mjs';

const H = 3600, cart = g => Object.entries(g).reduce((a, [k, v]) => a.flatMap(x => v.map(y => ({ ...x, [k]: y }))), [{}]);

export function prepare(tf) {             // tf: {M5, M15, H1, D1}
  const { M5: m5, M15: m15, H1: h1, D1: d1 } = tf, c = { m5, m15, h1, d1 };
  c.a5 = atr(m5); c.a15 = atr(m15); c.ah1 = atr(h1);
  c.s5 = structure(m5); c.s15 = structure(m15); c.sh1 = structure(h1);
  c.e50 = ema(h1, 50); c.e200 = ema(h1, 200);
  c.i15 = closedIndex(m15, TF.M15, m5.t, TF.M5); c.ih1 = closedIndex(h1, TF.H1, m5.t, TF.M5);
  c.day = new Map(); c.imp = {};
  const W = { asia: [1 * H, 9 * H], pre: [3 * H, 10 * H], orb: [16.5 * H, 16.75 * H] };
  for (let i = 0; i < m5.n; i++) {
    const d = m5.t[i] - m5.t[i] % 86400, s = m5.t[i] - d; let e = c.day.get(d);
    if (!e) c.day.set(d, e = { first: i });
    for (const k in W) if (s >= W[k][0] && s < W[k][1]) { const q = e[k] || (e[k] = { hi: -1e9, lo: 1e9, n: 0 }); q.hi = Math.max(q.hi, m5.h[i]); q.lo = Math.min(q.lo, m5.l[i]); q.n++; }
  }
  // previous real trading day (holiday stubs with a range under 30% of the 10-day mean are skipped)
  let prev = [];
  for (let j = 0; j < d1.n; j++) {
    const e = c.day.get(d1.t[j]);
    if (e && prev.length >= 3) { const m = prev.reduce((a, x) => a + x[0] - x[1], 0) / prev.length; const q = [...prev].reverse().find(x => x[0] - x[1] >= 0.3 * m); if (q) { e.ph = q[0]; e.pl = q[1]; } }
    prev.push([d1.h[j], d1.l[j]]); if (prev.length > 10) prev.shift();
  }
  return c;
}
export function h1Trend(c, i, mode) {      // 'ema' or 'st'
  const j = c.ih1[i]; if (j < 200 && mode === 'ema') return 0; if (j < 10) return 0;
  if (mode === 'st') return c.sh1.trend[j];
  return c.e50[j] > c.e200[j] && c.h1.c[j] > c.e50[j] ? 1 : c.e50[j] < c.e200[j] && c.h1.c[j] < c.e50[j] ? -1 : 0;
}
const why = (...r) => r;
function base(c, i) { const T = c.m5.t[i] + 300, d = c.m5.t[i] - c.m5.t[i] % 86400; return { T, d, s: T - d, j: c.i15[i], new15: T % 900 === 0, e: c.day.get(d) }; }

// latest impulse per M5 bar: a move of K * ATR(M15) inside one hour that is at its extreme
function impulses(c, K) {
  if (c.imp[K]) return c.imp[K];
  const n = c.m5.n, z = () => new Float64Array(n), r = { dir: new Int8Array(n), from: z(), to: z(), t0: z(), fresh: new Uint8Array(n), at: new Int32Array(n) };
  let dir = 0, from = 0, to = 0, t0 = 0, at = -1e6;
  for (let i = 12; i < n; i++) {
    const a = c.a15[Math.max(0, c.i15[i])]; let lo = i, hi = i;
    for (let k = i - 11; k <= i; k++) { if (c.m5.l[k] < c.m5.l[lo]) lo = k; if (c.m5.h[k] > c.m5.h[hi]) hi = k; }
    const up = lo < i && c.m5.c[i] - c.m5.l[lo] >= K * a && hi === i, dn = hi < i && c.m5.h[hi] - c.m5.c[i] >= K * a && lo === i;
    if (up || dn) { const d = up ? 1 : -1, o = c.m5.t[up ? lo : hi]; if (d !== dir || i - at > 24) { r.fresh[i] = 1; t0 = o; from = up ? c.m5.l[lo] : c.m5.h[hi]; } dir = d; to = up ? c.m5.h[i] : c.m5.l[i]; at = i; }
    else if (dir && i - at > 24) dir = 0;
    else if (dir > 0 && c.m5.h[i] > to) to = c.m5.h[i]; else if (dir < 0 && c.m5.l[i] < to) to = c.m5.l[i];
    r.dir[i] = dir; r.from[i] = from; r.to[i] = to; r.t0[i] = t0; r.at[i] = at;
  }
  return (c.imp[K] = r);
}
export const impulseState = (c, i, K = 2.5) => { const m = impulses(c, K); return { dir: m.dir[i], from: m.from[i], to: m.to[i], t0: m.t0[i], ageBars: i - m.at[i], fresh: !!m.fresh[i] }; };

function sweepBar(c, j, hi, lo, a) {       // M15 bar j pierces a level and closes back
  const b = c.m15;
  if (b.h[j] > hi && b.c[j] < hi && b.o[j] < hi) return { dir: -1, sl: b.h[j] + 0.1 * a, level: hi };
  if (b.l[j] < lo && b.c[j] > lo && b.o[j] > lo) return { dir: 1, sl: b.l[j] - 0.1 * a, level: lo };
  return null;
}

export const STRATEGIES = [
  { id: 'ASIA', name: 'Asian range: false break', grid: cart({ rr: [1, 1.5, 2, 3], tr: [0, 1] }),
    evaluate(c, i, p) {
      const { s, d, j, new15, e } = base(c, i); if (!new15 || s <= 9 * H || s > 16 * H || !e?.asia || e.asia.n < 60) return null;
      const q = sweepBar(c, j, e.asia.hi, e.asia.lo, c.a15[j]); if (!q || (p.tr && h1Trend(c, i, 'st') !== q.dir)) return null;
      return { dir: q.dir, type: 'market', sl: q.sl, key: d + 'A' + q.dir, level: q.level, why: why(`Osiyo diapazonining ${q.dir < 0 ? 'tepasi' : 'pasti'} ${q.level.toFixed(2)} teshildi`, 'M15 shami qaytib ichkarida yopildi') };
    } },
  { id: 'LONDON', name: 'London breakout', grid: cart({ rr: [1, 1.5, 2, 3], tr: [0, 1], sl: [0, 1] }),
    evaluate(c, i, p) {
      const { s, d, j, new15, e } = base(c, i); if (!new15 || s <= 10 * H || s > 13 * H || !e?.pre || e.pre.n < 60) return null;
      const x = c.m15.c[j], dir = x > e.pre.hi ? 1 : x < e.pre.lo ? -1 : 0; if (!dir || (p.tr && h1Trend(c, i, 'st') !== dir)) return null;
      return { dir, type: 'market', sl: p.sl ? x - dir * 1.5 * c.a15[j] : (e.pre.hi + e.pre.lo) / 2, key: d + 'L', level: dir > 0 ? e.pre.hi : e.pre.lo, why: why(`03:00–10:00 diapazoni (${(e.pre.hi - e.pre.lo).toFixed(1)}$) buzildi`, 'M15 shami tashqarida yopildi') };
    } },
  { id: 'PULLBACK', name: 'Pullback continuation', grid: cart({ f: [0.382, 0.5, 0.618], rr: [1, 1.5, 2], tm: ['ema', 'st'] }),
    evaluate(c, i, p) {
      const { new15, j } = base(c, i); if (!new15 || j < 30) return null; const dir = h1Trend(c, i, p.tm); if (!dir) return null;
      const q = c.s15, up = dir > 0; if (!(up ? q.newH[j] : q.newL[j])) return null;
      const top = q.sh[j], bot = q.sl[j], leg = top - bot; if (!(leg >= 2 * c.a15[j]) || (up ? !(top > q.psh[j] && q.slI[j] < q.shI[j]) : !(bot < q.psl[j] && q.shI[j] < q.slI[j]))) return null;
      const entry = up ? top - p.f * leg : bot + p.f * leg; if (up ? c.m15.c[j] <= entry : c.m15.c[j] >= entry) return null;
      return { dir, type: 'limit', entry, sl: up ? bot - 0.1 * c.a15[j] : top + 0.1 * c.a15[j], expiry: 240, key: 'P' + dir + c.m15.t[up ? q.shI[j] : q.slI[j]], level: up ? top : bot, why: why(`H1 trend ${up ? 'yuqoriga' : 'pastga'}, M15 da yangi ${up ? 'HH' : 'LL'}`, `${leg.toFixed(1)}$ harakatning ${(p.f * 100).toFixed(1)}% qaytishida limit order`) };
    } },
  { id: 'SWEEP', name: 'Liquidity sweep reversal', grid: cart({ rr: [1.5, 2, 3], tr: [0, 1], ent: [0, 1] }),
    evaluate(c, i, p) {
      const { j, e, d } = base(c, i), ev = c.s5.ev[i]; if (Math.abs(ev) !== 2 || j < 30) return null; const dir = Math.sign(ev), b = c.m5;
      if (p.tr && h1Trend(c, i, 'st') !== dir) return null;
      const L = dir < 0 ? [c.s15.sh[j], e?.ph] : [c.s15.sl[j], e?.pl]; let ext = b.h[i], lvl = null; if (dir > 0) ext = b.l[i];
      for (let k = i - 11; k <= i; k++) { if (k < 0) return null; ext = dir < 0 ? Math.max(ext, b.h[k]) : Math.min(ext, b.l[k]); }
      for (const v of L) if (v && (dir < 0 ? ext > v && b.c[i] < v : ext < v && b.c[i] > v)) lvl = v; if (lvl === null) return null;
      const sl = ext - dir * 0.15 * c.a5[i], lim = p.ent === 1;
      return { dir, type: lim ? 'limit' : 'market', entry: lim ? (b.c[i] + ext) / 2 : undefined, sl, expiry: 60, key: 'S' + d + dir + lvl.toFixed(1), level: lvl, why: why(`${dir < 0 ? 'Tepadagi' : 'Pastdagi'} likvidlik ${lvl.toFixed(2)} olindi`, 'M5 CHOCH tasdiqladi') };
    } },
  { id: 'RETEST', name: 'Trend continuation: BOS retest', grid: cart({ rr: [1, 1.5, 2, 3], k: [1, 1.5], tm: ['ema', 'st'] }),
    evaluate(c, i, p) {
      const { new15, j } = base(c, i); if (!new15 || j < 30) return null; const ev = c.s15.ev[j]; if (!ev) return null; const dir = Math.sign(ev); if (h1Trend(c, i, p.tm) !== dir) return null;
      const lvl = c.s15.lvl[j]; if (Math.abs(c.m15.c[j] - lvl) < 0.2 * c.a15[j]) return null;
      return { dir, type: 'limit', entry: lvl, sl: lvl - dir * p.k * c.a15[j], expiry: 180, key: 'R' + c.m15.t[j], level: lvl, why: why(`M15 ${Math.abs(ev) === 1 ? 'BOS' : 'CHOCH'} H1 trendi tomonga`, `buzilgan ${lvl.toFixed(2)} darajaga qaytish (retest) kutiladi`) };
    } },
  { id: 'VOLBRK', name: 'Volatility breakout', grid: cart({ rr: [1, 1.5, 2, 3], q: [2, 2.75], tr: [0, 1] }),
    evaluate(c, i, p) {
      const { new15, j } = base(c, i); if (!new15 || j < 30) return null; const b = c.m15; let hi = -1e9, lo = 1e9;
      for (let k = j - 8; k < j; k++) { hi = Math.max(hi, b.h[k]); lo = Math.min(lo, b.l[k]); }
      const a = c.a15[j - 1]; if (hi - lo > p.q * a || b.h[j] - b.l[j] < a) return null; const dir = b.c[j] > hi ? 1 : b.c[j] < lo ? -1 : 0; if (!dir || (p.tr && h1Trend(c, i, 'st') !== dir)) return null;
      return { dir, type: 'market', sl: dir > 0 ? lo : hi, key: 'V' + b.t[j], level: dir > 0 ? hi : lo, why: why(`2 soatlik siqilish (${(hi - lo).toFixed(1)}$) buzildi`, 'M15 shami tashqarida, kuchi ATR dan katta') };
    } },
  { id: 'IMPULSE', name: 'Impulse, then pullback', grid: cart({ K: [2.5, 3.5], f: [0.382, 0.5], conf: [0, 1], rr: [1, 1.5, 2] }),
    evaluate(c, i, p) {
      const m = impulses(c, p.K), dir = m.dir[i]; if (!dir) return null; const from = m.from[i], to = m.to[i], len = Math.abs(to - from), b = c.m5, sl = from + dir * 0.05 * len;
      if (!p.conf) { if (!m.fresh[i]) return null; const entry = to - dir * p.f * len; if ((b.c[i] - entry) * dir <= 0) return null; return { dir, type: 'limit', entry, sl, expiry: 120, key: 'I' + m.t0[i], level: to, why: why(`impuls ${Math.round(len * 100)} punkt`, `quvmaymiz: ${(p.f * 100).toFixed(1)}% qaytishda limit order`) }; }
      let deep = b.c[i]; for (let k = m.at[i] + 1; k <= i; k++) deep = dir > 0 ? Math.min(deep, b.l[k]) : Math.max(deep, b.h[k]);
      const ret = (to - deep) * dir / len; if (i - m.at[i] < 2 || ret < p.f || ret > p.f + 0.3) return null;
      const ok = dir > 0 ? b.c[i] > b.h[i - 1] && b.c[i] > b.o[i] : b.c[i] < b.l[i - 1] && b.c[i] < b.o[i]; if (!ok) return null;
      return { dir, type: 'market', sl, key: 'I' + m.t0[i], level: to, why: why(`impuls ${Math.round(len * 100)} punkt`, `narx ${(ret * 100).toFixed(0)}% qaytdi va M5 da yana burildi`) };
    } },
  { id: 'NYORB', name: 'New York open: break and retest', grid: cart({ rr: [1.5, 2, 3], tr: [0, 1] }),
    evaluate(c, i, p) {
      const { s, d, e } = base(c, i); if (s < 16.5 * H + 1500 || s > 19.5 * H + 300 || !e?.orb || e.orb.n < 3) return null;
      const b = c.m5, hi = e.orb.hi, lo = e.orb.lo; let brk = 0;
      for (let k = e.first; k <= i; k++) {
        if (b.t[k] - d < 16.75 * H) continue; const a = 0.1 * c.a5[i];
        const g = brk > 0 && b.l[k] <= hi + a && b.c[k] > hi ? 1 : brk < 0 && b.h[k] >= lo - a && b.c[k] < lo ? -1 : 0;
        if (g) { if (k !== i || (p.tr && h1Trend(c, i, 'st') !== g)) return null; return { dir: g, type: 'market', sl: (hi + lo) / 2, key: d + 'N', level: g > 0 ? hi : lo, why: why(`16:30–16:45 diapazoni ${lo.toFixed(2)}–${hi.toFixed(2)} buzildi`, 'chiziq retestda ushlab turdi') }; }
        brk = b.c[k] > hi ? 1 : b.c[k] < lo ? -1 : 0;
      }
      return null;
    } },
  { id: 'PDHL', name: 'Previous day high/low sweep', grid: cart({ rr: [1.5, 2, 3], tr: [0, 1] }),
    evaluate(c, i, p) {
      const { d, j, new15, e } = base(c, i); if (!new15 || !e?.ph) return null; const q = sweepBar(c, j, e.ph, e.pl, c.a15[j]); if (!q || (p.tr && h1Trend(c, i, 'st') !== q.dir)) return null;
      return { dir: q.dir, type: 'market', sl: q.sl, key: d + 'D' + c.m15.t[j], level: q.level, why: why(`kechagi kunning ${q.dir < 0 ? 'tepasi' : 'pasti'} ${q.level.toFixed(2)} teshildi`, 'M15 shami qaytib ichkarida yopildi') };
    } },
];
export const byId = Object.fromEntries(STRATEGIES.map(s => [s.id, s]));
export const HOURS = [3 * H, 21 * H];      // entries only inside these server hours

// Shared post-processing: entry reference, minimum/maximum stop, target. px = {bid, ask}
export function finish(c, i, sig, p, px) {
  const a = c.a15[c.i15[i]], entry = sig.type === 'limit' ? sig.entry : sig.dir > 0 ? px.ask : px.bid;
  let dist = (entry - sig.sl) * sig.dir; const min = Math.max(1.5, 0.35 * a);
  if (!(dist > 0) || dist > 6 * a) return null; if (dist < min) dist = min;
  return { ...sig, entry, sl: entry - sig.dir * dist, tp: entry + sig.dir * p.rr * dist, dist, rr: p.rr };
}
