// parse_mt5_optimization.js — MT5 optimization report (SpreadsheetML .xml, UTF-8 or UTF-16) -> CSV on stdout
// Usage: node parse_mt5_optimization.js report.xml [report.forward.xml]
// With a forward file the rows are joined on Pass and forward columns are prefixed with "fwd_".
const fs = require('fs');
function read(f) {
  const b = fs.readFileSync(f);
  const x = (b[0] === 0xFF && b[1] === 0xFE) ? b.slice(2).toString('utf16le') : b.toString('utf8');
  const rows = [];
  const rr = /<Row[^>]*>([\s\S]*?)<\/Row>/g; let m;
  while ((m = rr.exec(x)) !== null) {
    const cells = []; const cr = /<Data[^>]*>([\s\S]*?)<\/Data>/g; let c;
    while ((c = cr.exec(m[1])) !== null) cells.push(c[1].trim());
    if (cells.length) rows.push(cells);
  }
  return { head: rows[0], data: rows.slice(1) };
}
const a = read(process.argv[2]);
let out = [a.head.join(';')];
if (process.argv[3]) {
  const f = read(process.argv[3]);
  const pi = f.head.indexOf('Pass');
  const idx = {}; for (const r of f.data) idx[r[pi]] = r;
  const keep = f.head.map((h, i) => [h, i]).filter(([h]) => ['Forward Result', 'Back Result', 'Profit', 'Expected Payoff', 'Profit Factor', 'Recovery Factor', 'Sharpe Ratio', 'Custom', 'Equity DD %', 'Trades'].includes(h));
  out = [a.head.join(';') + ';' + keep.map(([h]) => 'fwd_' + h).join(';')];
  const api = a.head.indexOf('Pass');
  for (const r of a.data) { const g = idx[r[api]]; out.push(r.join(';') + ';' + keep.map(([, i]) => g ? g[i] : '').join(';')); }
} else for (const r of a.data) out.push(r.join(';'));
console.log(out.join('\n'));
