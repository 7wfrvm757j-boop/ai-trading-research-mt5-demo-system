// node research/run.mjs <dir with m1_hist.csv and m1_real.csv> [out dir]
import fs from 'node:fs'; import path from 'node:path';
import { TF, aggregate, makeBars } from '../lib/ta.mjs';
import { STRATEGIES, prepare } from '../lib/strategies.mjs';
import { baseRates, ratesText } from './rates.mjs';
import { backtest, stats, monteCarlo, COST } from '../lib/sim.mjs';
const dir = process.argv[2], out = process.argv[3] || dir, U = (y, m, d = 1) => Date.UTC(y, m - 1, d) / 1000, t0 = Date.now();
export const SPLIT = { TRAIN: [U(2023, 6), U(2025, 3)], VALID: [U(2025, 3), U(2025, 12)], OOS: [U(2025, 12), U(2027, 1)] };

export function loadM1(files) {
  const rows = []; for (const f of files) { if (!fs.existsSync(f)) continue; const s = fs.readFileSync(f, 'latin1'); let a = 0; while (a < s.length) { let b = s.indexOf('\n', a); if (b < 0) b = s.length; if (b - a > 20) rows.push(s.slice(a, b)); a = b + 1; } }
  const m = makeBars(rows.length); m.ah = new Float64Array(rows.length); m.al = new Float64Array(rows.length); let n = 0, last = 0; m.wide = 0; m.wideDay = 0;
  for (const r of rows) { const v = r.split(',').map(Number); if (!(v[0] > last)) continue; if (v[8] > 5) { m.wide++; if (v[0] % 86400 >= 10800 && v[7] > 3) m.wideDay++; else continue; } last = v[0]; m.t[n] = v[0]; m.o[n] = v[1]; m.h[n] = v[2]; m.l[n] = v[3]; m.c[n] = v[4]; m.ah[n] = v[5]; m.al[n] = v[6]; m.v[n] = v[7]; m.sp[n] = v[8]; n++; }
  m.n = n; for (const k of ['t', 'o', 'h', 'l', 'c', 'v', 'sp', 'ah', 'al']) m[k] = m[k].subarray(0, n); return m;
}
export function context(m1) {
  const tf = {}; for (const k of ['M5', 'M15', 'H1', 'D1']) tf[k] = aggregate(m1, TF[k]);
  const ctx = prepare(tf), map = new Int32Array(ctx.m5.n); let k = 0;
  for (let i = 0; i < ctx.m5.n; i++) { while (k < m1.n && m1.t[k] < ctx.m5.t[i] + 300) k++; map[i] = k; }
  return { ctx, map };
}
const inR = (tr, [a, b]) => tr.filter(x => x.t >= a && x.t < b), rnd = o => JSON.parse(JSON.stringify(o, (k, v) => typeof v === 'number' && !Number.isInteger(v) ? +v.toFixed(4) : v));

if (import.meta.url === (await import('node:url')).pathToFileURL(process.argv[1]).href) {
  const m1 = loadM1([path.join(dir, 'm1_hist.csv'), path.join(dir, 'm1_real.csv')]), { ctx, map } = context(m1), day = x => new Date(x * 1000).toISOString().slice(0, 10);
  console.log(`minutes ${m1.n} from ${day(m1.t[0])} to ${day(m1.t[m1.n - 1])}, loaded in ${Date.now() - t0} ms, minutes with spread over 5$: ${m1.wide} (kept in trading hours: ${m1.wideDay})`);
  const res = [], step = 3 * 30.44 * 86400;
  for (const S of STRATEGIES) {
    const all = S.grid.map(p => ({ p, tr: backtest(ctx, m1, map, S, p) }));
    for (const a of all) { a.TRAIN = stats(inR(a.tr, SPLIT.TRAIN)); a.VALID = stats(inR(a.tr, SPLIT.VALID)); }
    const pick = (list, f) => list.reduce((b, a) => (f(a).n >= 40 && (!b || f(a).t > f(b).t) ? a : b), null) || all[0];
    const best = pick(all, a => a.TRAIN), OOS = stats(inR(best.tr, SPLIT.OOS));
    // walk-forward: choose on 9 months, trade the next 3
    const wf = []; let wins = 0, win = 0;
    for (let a = SPLIT.TRAIN[0]; a + 4 * step <= m1.t[m1.n - 1] + step * 0.5; a += step) { const b = a + 3 * step, z = all.map(q => ({ q, s: stats(inR(q.tr, [a, b])) })).reduce((x, y) => (y.s.n >= 15 && (!x || y.s.t > x.s.t) ? y : x), null); if (!z) continue; const u = inR(z.q.tr, [b, b + step]); wf.push(...u); win++; if (stats(u).sum > 0) wins++; }
    const stress = stats(backtest(ctx, m1, map, S, best.p, { from: SPLIT.OOS[0], extra: 0.2 })), late = best.tr.filter(x => x.t >= SPLIT.VALID[0]);
    const stable = all.filter(a => a.TRAIN.exp > 0 && a.VALID.exp > 0).length / all.length, W = stats(wf), mc = monteCarlo(late);
    const exits = Object.fromEntries(['target', 'breakeven', 'trail', 'thirds'].map(e => { const z = e === 'target' ? best.tr : backtest(ctx, m1, map, S, best.p, { exit: e }); return [e, Object.fromEntries(Object.entries(SPLIT).map(([k, v]) => { const u = stats(inR(z, v)); return [k, { n: u.n, exp: u.exp, pf: u.pf, dd: u.dd }]; }))]; }));
    const mean = f => { const z = all.filter(f); return Object.fromEntries(['TRAIN', 'VALID'].map(k => [k, z.reduce((a, q) => a + q[k].exp, 0) / z.length])); }, ema = S.grid[0].tm ? { ema: mean(q => q.p.tm === 'ema'), structure: mean(q => q.p.tm === 'st') } : null;
    const gate = { 'TRAIN > 0': best.TRAIN.exp > 0, 'VALID > 0': best.VALID.exp > 0, 'OOS PF >= 1.10': OOS.pf >= 1.1 && OOS.n >= 30, 'Walk-forward > 0': W.sum > 0, 'Parameters stable >= 60%': stable >= 0.6, 'Extra cost 0.20$ OOS > 0': stress.exp > 0, 'Monte Carlo ruin < 5%': !!mc && mc.ruin < 0.05 && mc.lossProb < 0.25 };
    const passed = Object.values(gate).every(Boolean);
    res.push(rnd({ id: S.id, name: S.name, combos: all.length, params: best.p, TRAIN: best.TRAIN, VALID: best.VALID, OOS, walkForward: { ...W, windows: win, positive: wins }, stability: stable, positiveBoth: all.filter(a => a.TRAIN.exp > 0 && a.VALID.exp > 0).length, exits, ema, stress, monteCarlo: mc, gate, passedModel: passed, curve: best.tr.map(x => [x.t, x.r]) }));
    const f = s => `n=${String(s.n).padStart(4)} win=${(s.win * 100).toFixed(0)}% PF=${s.pf.toFixed(2)} exp=${s.exp.toFixed(3)}R sum=${s.sum.toFixed(1)}R dd=${s.dd.toFixed(1)}R t=${s.t.toFixed(1)}`;
    console.log(`\n${S.id} ${JSON.stringify(best.p)}  ${passed ? 'PASS' : 'FAIL: ' + Object.entries(gate).filter(x => !x[1]).map(x => x[0]).join('; ')}\n  TRAIN ${f(best.TRAIN)}\n  VALID ${f(best.VALID)}\n  OOS   ${f(OOS)}  0.01 lot ${OOS.usd.toFixed(0)}$\n  WF    ${f(W)} windows+ ${wins}/${win}\n  stable ${(stable * 100).toFixed(0)}%  stress exp ${stress.exp.toFixed(3)}R  MC dd95 ${mc ? (mc.dd95 * 100).toFixed(1) : '-'}% loss prob ${mc ? (mc.lossProb * 100).toFixed(0) : '-'}% ruin ${mc ? (mc.ruin * 100).toFixed(1) : '-'}%`);
    console.log('  exits (exp R, TRAIN/VALID/OOS) ' + Object.entries(exits).map(([k, v]) => `${k} ${v.TRAIN.exp.toFixed(3)}/${v.VALID.exp.toFixed(3)}/${v.OOS.exp.toFixed(3)}`).join('  ') + (ema ? `\n  trend filter (mean exp TRAIN/VALID) EMA ${ema.ema.TRAIN.toFixed(3)}/${ema.ema.VALID.toFixed(3)}  structure ${ema.structure.TRAIN.toFixed(3)}/${ema.structure.VALID.toFixed(3)}` : ''));
    fs.writeFileSync(path.join(out, `signals_${S.id}.csv`), inR(best.tr, SPLIT.OOS).map(x => [x.sig, x.dir, x.type === 'limit' ? 1 : 0, x.entry.toFixed(2), x.sl.toFixed(2), x.tp.toFixed(2), x.expiry, (x.dist * 1).toFixed(2), best.p.rr].join(',')).join('\n') + '\n');
  }
  const rates = baseRates(ctx, m1, map); console.log(ratesText(rates)); fs.writeFileSync(path.join(out, 'rates.json'), JSON.stringify(rnd(rates)));
  fs.writeFileSync(path.join(out, 'research.json'), JSON.stringify({ source: 'MT5 tester export, MetaQuotes-Demo XAUUSD', made: new Date().toISOString(), minutes: m1.n, from: day(m1.t[0]), to: day(m1.t[m1.n - 1]), split: Object.fromEntries(Object.entries(SPLIT).map(([k, v]) => [k, v.map(day)])), cost: COST, strategies: res }));
  console.log(`\ndone in ${((Date.now() - t0) / 1000).toFixed(1)} s, ${STRATEGIES.reduce((a, s) => a + s.grid.length, 0)} parameter sets`);
}
