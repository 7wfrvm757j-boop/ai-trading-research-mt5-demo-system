// node research/compare.mjs <mt5 dir> <research dir> : joins the simulator's trades with the MT5 real-tick replay, trade by trade.
import fs from 'node:fs'; import path from 'node:path';
import { loadM1, context, SPLIT } from './run.mjs'; import { byId } from '../lib/strategies.mjs'; import { backtest } from '../lib/sim.mjs';
const [, , dir, rdir] = process.argv, R = JSON.parse(fs.readFileSync(path.join(rdir, 'research.json'), 'utf8')), out = {};
const m1 = loadM1([path.join(dir, 'm1_hist.csv'), path.join(dir, 'm1_real.csv')]), { ctx, map } = context(m1), H = t => new Date(t * 1000).toISOString().slice(5, 16);
for (const id of ['RETEST', 'PULLBACK', 'SWEEP', 'VOLBRK']) {
  const f = path.join(dir, `replay_${id}.csv`); if (!fs.existsSync(f)) continue; const p = R.strategies.find(s => s.id === id).params;
  const sim = backtest(ctx, m1, map, byId[id], p).filter(x => x.t >= SPLIT.OOS[0]), mt = fs.readFileSync(f, 'utf8').trim().split('\n').filter(l => /^\d/.test(l)).map(l => l.split(',').map(Number));
  let diff = 0, same = 0, lost = 0; const big = [], how = {};
  for (const x of sim) { const y = mt.find(q => Math.abs(q[0] - x.t) <= 180 && q[1] === x.dir); if (!y) { lost++; continue; } const d = y[3] - x.usd; diff += d; if (Math.abs(d) < 1) same++; else { big.push([d, x, y]); how[x.how] = (how[x.how] || 0) + 1; } }
  big.sort((a, b) => a[0] - b[0]); const s1 = sim.reduce((a, x) => a + x.usd, 0), s2 = mt.reduce((a, y) => a + y[3], 0); out[id] = { trades: sim.length, simUsd: +s1.toFixed(2), mt5Usd: +s2.toFixed(2), withinOneDollar: same, unmatched: lost };
  console.log(`${id}: sim ${sim.length} trades ${s1.toFixed(0)}$, MT5 ${mt.length} trades ${s2.toFixed(0)}$, within 1$: ${same}, unmatched ${lost}, differing by sim exit ${JSON.stringify(how)}`);
  for (const [d, x, y] of [...big.slice(0, 5), ...big.slice(-2)]) console.log(`   ${H(x.t)} ${x.dir > 0 ? 'BUY' : 'SELL'} ${x.type} sim ${x.entry.toFixed(2)} sl ${x.sl.toFixed(2)} tp ${x.tp.toFixed(2)} ${x.how} ${H(x.exit)} ${x.usd.toFixed(2)}$ | MT5 ${H(y[0])} ${y[2].toFixed(2)} ${y[3].toFixed(2)}$`);
}
fs.writeFileSync(path.join(rdir, 'replay.json'), JSON.stringify(out));
