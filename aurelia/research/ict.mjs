// Institutional Liquidity model on M5. RESEARCH ONLY: not imported by the live system. Rule fixed on 2026-12-29 before the first run on MT5 prices.
// Price and tick counts cannot show who trades. "Institutional" below means only: fast one-sided movement that leaves a gap. It is a hypothesis, not a view of bank orders.
//
// SELL (BUY is the same rule turned over). All values come from closed bars.
//  1 Pools  Asian high (01:00-09:00 server, used after 09:00), previous day high, equal highs (last two M15 swing highs within 0.1 ATR M15, alive 24 h).
//  2 Sweep  an M5 bar trades above an untouched pool, and within 3 bars an M5 bar closes back below it. Depth at most 1.5 ATR(M15). Each pool counts once.
//  3 MSS    within 24 bars (2 h) an M5 bar closes below the last confirmed M5 swing low (BOS or CHOCH down). A close beyond the sweep's extreme cancels the setup.
//  4 Displacement  a down bar between the extreme and the MSS (or up to 2 bars later) with body >= disp x ATR(M5) and >= 60% of its range,
//    and a fair value gap around it (low of the bar before > high of the bar after, at least 0.1 ATR M5). The largest such gap is used.
//  5 Entry  sell limit, valid 2 h: ent FVG = middle of the gap; ent OB = open of the last up bar before the displacement bar (order block retest).
//  6 Stop   0.15 ATR(M5) beyond the extreme. Target rr times the stop.
//  7 Sessions  signal in London 09:00-13:00 or New York 15:00-19:00 server time.
//  8 Options tested: disp 1 / 1.5; tr 1 = H1 structure trend agrees; flow 1 = Momentum and Volume analysts agree; rr 1.5 / 2 / 3; ent. 48 sets.
import { h1Trend } from '../lib/strategies.mjs';
const H = 3600, cart = g => Object.entries(g).reduce((a, [k, v]) => a.flatMap(x => v.map(y => ({ ...x, [k]: y }))), [{}]);
export const SESSIONS = { London: [9 * H, 13 * H], NewYork: [15 * H, 19 * H] };
export function setups(c, disp, count = null) {                // one pass: at[i] = setups that became complete at the close of M5 bar i
  const key = 'ict' + disp; if (c[key] && !count) return c[key]; const b = c.m5, at = new Map(), pools = new Map(), act = { 1: null, '-1': null }, n = k => { if (count) count[k] = (count[k] || 0) + 1; };
  for (let i = 100; i < b.n; i++) {
    const day = b.t[i] - b.t[i] % 86400, s = b.t[i] - day, e = c.day.get(day), j = c.i15[i], a5 = c.a5[i], a15 = c.a15[j]; if (j < 30 || !(a5 > 0)) continue;
    const put = (d, name, id, L) => { const k = d + name + id; if (Number.isFinite(L) && Math.abs(L) < 1e8 && !pools.has(k)) pools.set(k, { d, name, L, from: i, hit: -1 }); };
    if (e?.asia && e.asia.n >= 60 && s >= 9 * H) { put(-1, 'Asia', day, e.asia.hi); put(1, 'Asia', day, e.asia.lo); }
    if (e?.ph) { put(-1, 'Kecha', day, e.ph); put(1, 'Kecha', day, e.pl); }
    if (j !== c.i15[i - 1]) { const q = c.s15; if (q.newH[j] && Math.abs(q.sh[j] - q.psh[j]) <= 0.1 * a15) put(-1, 'Teng', c.m15.t[q.shI[j]], Math.max(q.sh[j], q.psh[j])); if (q.newL[j] && Math.abs(q.sl[j] - q.psl[j]) <= 0.1 * a15) put(1, 'Teng', c.m15.t[q.slI[j]], Math.min(q.sl[j], q.psl[j])); }
    for (const [k, p] of pools) {
      const up = x => -p.d * x, X = p.d < 0 ? b.h : b.l; if (i - p.from > 288) { pools.delete(k); continue; } if (p.done) continue;
      if (p.hit < 0) { if (!(up(X[i]) > up(p.L))) continue; p.hit = i; } if (i - p.hit > 2) { p.done = true; n("teshildi, qaytmadi"); continue; } if (!(up(b.c[i]) < up(p.L))) continue;
      p.done = true; let x = p.hit; for (let q = p.hit; q <= i; q++) if (up(X[q]) > up(X[x])) x = q; if (up(X[x]) - up(p.L) > 1.5 * a15) { n("teshildi, juda chuqur"); continue; } n('sweep ' + p.name); n('sweep');
      act[p.d] = { d: p.d, pool: p.name, L: p.L, hit: p.hit, i, x, ext: X[x], mss: -1 };
    }
    for (const d of [-1, 1]) {
      const z = act[d]; if (!z) continue; const up = x => -d * x, X = d < 0 ? b.h : b.l, N = d < 0 ? b.l : b.h;       // N: the near side of a bar (low for SELL)
      if (i > z.i && up(b.c[i]) > up(z.ext)) { act[d] = null; n('bekor: narx sweep chekkasidan o\'tib yopildi'); continue; } if (z.mss < 0 && up(X[i]) > up(z.ext)) { z.ext = X[i]; z.x = i; }
      if (z.mss < 0) { if (i - z.i > 24) { act[d] = null; n("MSS bo'lmadi"); continue; } if (Math.sign(c.s5.ev[i]) !== d) continue; z.mss = i; z.kind = Math.abs(c.s5.ev[i]) === 2 ? 'CHOCH' : 'BOS'; z.swing = c.s5.lvl[i]; n('MSS'); }
      if (i - z.mss > 2) { act[d] = null; n('displacement yoki FVG yo\'q'); continue; }
      let g = null; for (let q = z.x + 1; q < i; q++) { const body = (b.c[q] - b.o[q]) * d, r = b.h[q] - b.l[q]; if (body < disp * c.a5[q - 1] || body < 0.6 * r) continue; const size = up(N[q - 1]) - up(X[q + 1]); if (size < 0.1 * a5 || (g && size <= g.size)) continue; g = { q, size, body, near: X[q + 1], far: N[q - 1] }; }
      if (!g) continue; let ob = -1; for (let q = g.q - 1; q >= Math.max(0, g.q - 12); q--) if ((b.c[q] - b.o[q]) * d < 0) { ob = q; break; } act[d] = null; n('displacement + FVG');
      let v = 0; for (let k = g.q - 48; k < g.q; k++) v += b.v[k] / 48; const T = b.t[i] + 300;
      const o = { ...z, gap: g, ob, vol: v ? b.v[g.q] / v : 0, push: (b.c[i] - z.ext) * d / a5, a5, T, sec: T % 86400 }; if (!at.has(i)) at.set(i, []); at.get(i).push(o);
    }
  }
  return (c[key] = at);
}
// Nine analysts look at one setup. Each gives its own yes or no with the number behind it. Risk and spread are judged with the real account state later.
export function analysts(c, i, z, p) {
  const d = z.d, b = c.m5, side = d > 0 ? 'BUY' : 'SELL', entry = p.ent === 'OB' ? (z.ob < 0 ? NaN : b.o[z.ob]) : (z.gap.near + z.gap.far) / 2, sl = z.ext - d * 0.15 * z.a5, ses = Object.keys(SESSIONS).find(k => z.sec >= SESSIONS[k][0] && z.sec < SESSIONS[k][1]), h1 = h1Trend(c, i, 'st'), r = (id, ok, why) => ({ id, ok, stance: ok ? side : 'NO TRADE', why });
  const ahead = (entry - b.c[i]) * d < 0, room = (entry - sl) * d > 0, A = [
    r('Liquidity Analyst', true, `${z.pool} ${z.L.toFixed(2)} teshildi (${z.ext.toFixed(2)}) va qaytib yopildi`),
    r('Institutional Behavior Analyst', true, `displacement ${(z.gap.body / z.a5).toFixed(2)} ATR, FVG ${z.gap.size.toFixed(2)} $`),
    r('Market Structure Analyst', !p.tr || h1 === d, `${z.kind} ${z.swing.toFixed(2)}, H1 ${h1 > 0 ? 'BUY' : h1 < 0 ? 'SELL' : 'NEUTRAL'}`),
    r('Session Analyst', !!ses, ses || 'sessiyadan tashqari'),
    r('Momentum Analyst', !p.flow || z.push >= 2, `chekkadan ${z.push.toFixed(2)} ATR (kerak 2)`),
    r('Volume Analyst', !p.flow || z.vol >= 1.3, `tik hajm ${z.vol.toFixed(2)}x (kerak 1.3)`),
    r('Entry Confirmation Analyst', ahead && room, Number.isFinite(entry) ? `limit ${entry.toFixed(2)}, yopilish ${b.c[i].toFixed(2)}` : 'order block yo\'q')];
  const g = z.gap, sw = d < 0 ? Math.max(...b.h.subarray(z.hit, i + 1)) : Math.min(...b.l.subarray(z.hit, i + 1)), again = d < 0 ? b.l[g.q - 1] - b.h[g.q + 1] : b.l[g.q + 1] - b.h[g.q - 1], fine = Math.abs(again - g.size) < 1e-6 && g.q + 1 <= i && z.i <= z.mss && z.mss <= i && (sw - z.L) * -d > 0 && (b.c[z.mss] - z.swing) * d > 0;
  A.push(r('Independent Reviewer', fine, fine ? 'sweep, MSS va FVG shamlardan qayta hisoblandi' : 'qayta hisob mos emas')); return { A, entry, sl };
}
export const ICT = { id: 'ICT', name: 'Institutional liquidity: sweep, MSS, FVG/OB', grid: cart({ ent: ['FVG', 'OB'], disp: [1, 1.5], tr: [0, 1], flow: [0, 1], rr: [1.5, 2, 3] }),
  evaluate(c, i, p) {
    const L = setups(c, p.disp).get(i); if (!L) return null; const ok = L.map(z => ({ z, ...analysts(c, i, z, p) })).filter(q => q.A.every(a => a.ok)); if (ok.length !== 1) return null; const { z, entry, sl } = ok[0];
    return { dir: z.d, type: 'limit', entry, sl, expiry: 120, key: 'I' + z.d + c.m5.t[z.hit] + z.pool, level: z.L, pool: z.pool, why: ok[0].A.map(a => a.why) };
  } };
