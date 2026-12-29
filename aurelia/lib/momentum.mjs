// M5 momentum: finds impulses of 1000-2000 points (10-20 $) and waits for a confirmation. One definition for the backtest, the live scanner and the journal.
// BUY and SELL go through the same lines (d = 1 or -1). Every value at bar i uses only bars closed at i. The rules were written down before the first test run.
import { h1Trend } from './strategies.mjs';
export const RULE = { minPt: 1000, maxPt: 2000, bars: 6, body: 0.55, volume: 1.3, volBars: 48, cancel: 0.618, ageBars: 12, minPull: 0.25, flat: 0.382, waitCont: 3, lateRun: 0.5, lateBreak: 0.15 };
const PT = 0.01, H = 3600, cart = g => Object.entries(g).reduce((a, [k, v]) => a.flatMap(x => v.map(y => ({ ...x, [k]: y }))), [{}]);

// the impulse that ends at bar i, with every measured value, or null when there is no move of the needed size
export function impulseAt(c, i, K) {
  const b = c.m5, W = RULE; let best = null;
  for (const d of [1, -1]) for (let w = 2; w <= W.bars; w++) {
    const s = i - w + 1; if (s <= W.volBars + 15) break; const lo = d > 0 ? b.l : b.h, hi = d > 0 ? b.h : b.l; let ok = true;
    for (let k = s; k <= i; k++) if ((lo[k] - lo[s]) * d < 0 || (hi[i] - hi[k]) * d < 0) { ok = false; break; }
    if (!ok) continue; const len = (hi[i] - lo[s]) * d; if (len < W.minPt * PT - 1e-9 || (best && len <= best.len)) continue;
    let body = 0, range = 0, v = 0, v0 = 0; for (let k = s; k <= i; k++) { body += (b.c[k] - b.o[k]) * d; range += b.h[k] - b.l[k]; v += b.v[k]; } for (let k = s - W.volBars; k < s; k++) v0 += b.v[k];
    best = { dir: d, s, t0: b.t[s], from: lo[s], to: hi[i], len, points: Math.round(len / PT), bars: w, atr: len / c.a5[s - 1], body: range ? body / range : 0, volume: v0 ? v / w / (v0 / W.volBars) : 0 };
  }
  if (!best) return null; best.bad = [];
  if (best.points > W.maxPt) best.bad.push(`${W.maxPt} punktdan katta`); if (best.atr < K) best.bad.push(`ATR ga nisbatan kichik (${best.atr.toFixed(1)}x, kerak ${K}x)`); if (best.body < W.body) best.bad.push(`sham tanasi zaif (${(best.body * 100).toFixed(0)}%, kerak ${Math.round(W.body * 100)}%)`); if (best.volume < W.volume) best.bad.push(`hajm past (${best.volume.toFixed(2)}x, kerak ${W.volume}x)`);
  return best;
}
// state of the scanner after every closed bar: q.phase is null, 'kutish' (waiting for a confirmation), 'bekor' (over) or 'rad' (move of the size, but a filter failed)
export function scan(c, K) {
  const key = 'mom' + K; if (c[key]) return c[key]; const b = c.m5, W = RULE, n = b.n, out = new Array(n).fill(null); let q = null;
  for (let i = W.volBars + 20; i < n; i++) {
    let end = null; const conf = {};
    if (q && b.t[i] - b.t[i - 1] > 2 * H) q = null;                                                   // nothing is carried over a closed market
    if (q) {
      const d = q.dir, hi = d > 0 ? b.h : b.l, lo = d > 0 ? b.l : b.h, age = i - q.at, c0 = b.c[i], turn = (c0 - b.o[i]) * d > 0; q.deep = (lo[i] - q.deep) * d < 0 ? lo[i] : q.deep; q.ret = (q.to - q.deep) * d / q.len;
      if (q.ret > W.cancel) end = `${(q.ret * 100).toFixed(0)}% qaytdi, impuls bekor`;
      else if ((hi[i] - q.to) * d > 0) {
        if (age >= W.waitCont && q.ret <= W.flat && (c0 - q.to) * d > 0) { if ((c0 - q.to) * d <= W.lateBreak * q.len) conf.cont = true; else conf.late = 'davomiylikda narx uzoqlashgan'; end = conf.cont ? 'davomiylik tasdiqlandi' : conf.late; }
        else { q.to = hi[i]; q.at = i; q.deep = c0; q.len = (q.to - q.from) * d; q.points = Math.round(q.len / PT); q.ret = 0; if (q.points > W.maxPt) end = `${W.maxPt} punktdan oshib ketdi`; }
      } else if (age > W.ageBars) end = "1 soatda tasdiq bo'lmadi";
      else if (age >= 2 && turn) {
        const near = (c0 - q.deep) * d <= W.lateRun * q.len, prev = d > 0 ? b.h[i - 1] : b.l[i - 1], a = 0.1 * c.a5[i];
        const pull = q.ret >= W.minPull && (c0 - prev) * d > 0, ret = Number.isFinite(q.level) && (q.level - q.from) * d > 0 && (q.to - q.level) * d > 0 && (lo[i] - q.level) * d <= a && (c0 - q.level) * d > 0;
        if (pull) near ? conf.pull = true : conf.late = 'qaytishdan keyin narx uzoqlashgan'; if (ret) near ? conf.retest = true : conf.late ||= 'retestdan keyin narx uzoqlashgan';
      }
    }
    const y = impulseAt(c, i, K);
    if (!end && q && y && !y.bad.length && y.dir !== q.dir) end = 'qarshi impuls chiqdi';
    if (q) out[i] = { ...q, bar: i, phase: end ? 'bekor' : 'kutish', note: end, conf };
    if (end) q = null;
    if (!q && y && !(out[i] && out[i].t0 === y.t0)) {
      if (y.bad.length) { if (!out[i]) out[i] = { ...y, at: i, bar: i, phase: 'rad', note: y.bad.join('; '), conf: {} }; }
      else { q = { ...y, at: i, deep: b.c[i], ret: 0, level: y.dir > 0 ? c.s5.sh[y.s] : c.s5.sl[y.s] }; if (!out[i]) out[i] = { ...q, bar: i, phase: 'kutish', note: 'yangi impuls', conf: {}, fresh: true }; }
    }
  }
  return (c[key] = out);
}
const NAME = { pull: 'qaytishdan (pullback) keyin M5 yana burildi', retest: 'buzilgan daraja retestda ushlab turdi', cont: "to'xtab turgach impuls davom etdi" };
export const MOMENTUM = {
  id: 'MOMENTUM', name: 'M5 momentum: impulse 1000-2000 points, then confirmation', grid: cart({ mode: ['pull', 'retest', 'cont'], K: [2, 3], rr: [1, 1.5, 2], tr: [0, 1] }),
  evaluate(c, i, p) {
    const q = scan(c, p.K)[i]; if (!q || !q.conf[p.mode]) return null; if (p.tr && h1Trend(c, i, 'st') !== q.dir) return null;
    return { dir: q.dir, type: 'market', sl: q.deep - q.dir * 0.2 * c.a5[i], key: 'M' + q.t0 + p.mode, level: q.to, why: [`${q.points} punktlik M5 impuls, hajm ${q.volume.toFixed(1)}x, ATR ${q.atr.toFixed(1)}x, tana ${(q.body * 100).toFixed(0)}%`, NAME[p.mode]] };
  },
};
// one line per move for the journal and the dashboard: what was seen, how it was measured and how it ended. Overlapping refused windows of one move are one line.
export function episodes(c, K, from) {
  const S = scan(c, K), out = []; for (let i = 0; i < c.m5.n; i++) {
    const q = S[i]; if (!q || c.m5.t[i] < from) continue; const T = c.m5.t[i] + 300, acc = q.phase !== 'rad'; let e = null;
    for (let k = out.length - 1; k >= Math.max(0, out.length - 4) && !e; k--) { const o = out[k]; if (acc ? o.accepted && o.t0 === q.t0 && o.dir === q.dir : !o.accepted && o.dir === q.dir && T - o.last <= 1800) e = o; }
    if (!e) out.push(e = { t0: q.t0, first: T, dir: q.dir, accepted: acc, confirmed: [] }); if (acc || !e.points || q.points >= e.points) Object.assign(e, { points: q.points, atr: +q.atr.toFixed(2), volume: +q.volume.toFixed(2), body: +q.body.toFixed(2), from: q.from, to: q.to, note: q.note });
    e.last = T; e.phase = q.phase; e.ret = q.ret === undefined ? null : +q.ret.toFixed(2); if (acc && q.phase === 'kutish') e.note = q.conf.late || (q.fresh ? 'yangi impuls' : 'tasdiq kutilmoqda'); for (const k of ['pull', 'retest', 'cont']) if (q.conf[k]) e.confirmed.push({ kind: k, t: T }); if (acc && q.phase === 'kutish' && e.confirmed.length && !q.conf.late) e.note = 'tasdiq chiqdi';
  } return out;
}
