// mt5_deals_stats.js — independent re-check of an MT5 tester deals CSV (from parse_mt5_report.js).
// Pairs in/out deals per order sequence, computes net P/L (profit+commission+swap), R multiples
// (R = net / (balance_before_entry * riskPct)), and statistics per pre-declared split.
// Usage: node mt5_deals_stats.js deals.csv riskPct trainEnd validEnd
//   e.g. node mt5_deals_stats.js x_deals.csv 0.25 2024.12.31 2025.12.31
const fs = require('fs');
const [file, riskArg, trainEnd, validEnd] = process.argv.slice(2);
const riskPct = parseFloat(riskArg || '0.25') / 100;
const lines = fs.readFileSync(file, 'utf8').trim().split(/\r?\n/).slice(1).map(l => l.split(';'));
const num = s => parseFloat((s || '0').replace(/\s/g, '')) || 0;
const trades = [];
let open = null, bal = 0;
for (const c of lines) {
  const [time, , sym, type, dir, vol, price, , comm, swap, profit, balance, comment] = c;
  if (type === 'balance') { bal = num(balance); continue; }
  if (dir === 'in') { open = { time, side: type, vol: num(vol), entry: num(price), balBefore: bal, comm: num(comm) }; bal = num(balance); continue; }
  if ((dir === 'out' || dir === 'out by') && open) {
    const net = num(profit) + num(comm) + num(swap) + open.comm;
    trades.push({ ...open, exitTime: time, exit: num(price), net, swap: num(swap), R: net / (open.balBefore * riskPct), reason: comment });
    bal = num(balance); open = null;
  }
}
function stats(t) {
  const n = t.length; if (!n) return { n: 0 };
  const R = t.map(x => x.R), net = t.map(x => x.net);
  const mean = R.reduce((a, b) => a + b, 0) / n;
  const sd = Math.sqrt(R.reduce((a, b) => a + (b - mean) ** 2, 0) / (n - 1));
  const tstat = mean / (sd / Math.sqrt(n));
  // one-sided p for mean>0, normal approximation (n>=30) via erfc
  const erfc = x => { const z = Math.abs(x), tt = 1 / (1 + 0.5 * z); const r = tt * Math.exp(-z * z - 1.26551223 + tt * (1.00002368 + tt * (0.37409196 + tt * (0.09678418 + tt * (-0.18628806 + tt * (0.27886807 + tt * (-1.13520398 + tt * (1.48851587 + tt * (-0.82215223 + tt * 0.17087277))))))))); return x >= 0 ? r : 2 - r; };
  const p = 0.5 * erfc(tstat / Math.SQRT2);
  const gw = net.filter(x => x > 0).reduce((a, b) => a + b, 0), gl = -net.filter(x => x < 0).reduce((a, b) => a + b, 0);
  // bootstrap 95% CI of mean R (fixed seed LCG for reproducibility)
  let seed = 12345; const rnd = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
  const means = []; for (let b = 0; b < 5000; b++) { let s = 0; for (let i = 0; i < n; i++) s += R[Math.floor(rnd() * n)]; means.push(s / n); }
  means.sort((a, b) => a - b);
  let eq = 0, peak = 0, mdd = 0, cl = 0, mcl = 0;
  for (const x of net) { eq += x; peak = Math.max(peak, eq); mdd = Math.max(mdd, peak - eq); if (x < 0) { cl++; mcl = Math.max(mcl, cl); } else cl = 0; }
  return { n, win: (100 * net.filter(x => x > 0).length / n).toFixed(1) + '%', pf: (gw / gl).toFixed(2), expR: mean.toFixed(3), ci95: '[' + means[124].toFixed(3) + ', ' + means[4874].toFixed(3) + ']', p: p.toFixed(4), net: net.reduce((a, b) => a + b, 0).toFixed(2), swap: t.reduce((a, b) => a + b.swap, 0).toFixed(2), maxDD$: mdd.toFixed(2), maxConsecLoss: mcl };
}
const tr = trades.filter(x => x.time <= trainEnd + ' 23:59:59');
const va = trades.filter(x => x.time > trainEnd + ' 23:59:59' && x.time <= validEnd + ' 23:59:59');
const oo = trades.filter(x => x.time > validEnd + ' 23:59:59');
const out = { ALL: stats(trades), TRAIN: stats(tr), VALID: stats(va), OOS: stats(oo),
  long: stats(trades.filter(x => x.side === 'buy')), short: stats(trades.filter(x => x.side === 'sell')),
  exits: { tp: trades.filter(x => /^tp/.test(x.reason)).length, sl: trades.filter(x => /^sl/.test(x.reason)).length, other: trades.filter(x => !/^(tp|sl)/.test(x.reason)).length } };
console.log(JSON.stringify(out, null, 1));
