// parse_mt5_report.js — convert an MT5 Strategy Tester HTML report into
//   <name>_summary.txt (key/value statistics as printed by MT5) and
//   <name>_deals.csv   (every deal row: time;deal;symbol;type;direction;volume;price;order;commission;swap;profit;balance;comment)
// Usage: node tools\parse_mt5_report.js "<report.htm>"
const fs = require('fs');
const path = require('path');
const file = process.argv[2];
if (!file) { console.log('usage: node parse_mt5_report.js report.htm'); process.exit(2); }
let buf = fs.readFileSync(file);
let html = (buf[0] === 0xFF && buf[1] === 0xFE) ? buf.slice(2).toString('utf16le') : buf.toString('utf8');
const clean = s => s.replace(/<[^>]+>/g, '').replace(/&nbsp;/g, ' ').replace(/&amp;/g, '&').replace(/\s+/g, ' ').trim();
const rows = [];
const trRe = /<tr[^>]*>([\s\S]*?)<\/tr>/gi;
let m;
while ((m = trRe.exec(html)) !== null) {
  const cells = [];
  const tdRe = /<t[dh][^>]*>([\s\S]*?)<\/t[dh]>/gi;
  let c;
  while ((c = tdRe.exec(m[1])) !== null) cells.push(clean(c[1]));
  rows.push(cells);
}
// summary: cells ending with ':' followed by a value
const summary = [];
for (const r of rows) {
  for (let i = 0; i < r.length - 1; i++) {
    if (r[i].endsWith(':') && r[i + 1] !== '') summary.push(r[i] + ' ' + r[i + 1]);
  }
}
// deals table, language-independent: deal rows have exactly 13 cells, a date in cell 0 and an
// integer deal id in cell 1 (the orders table has 11 cells, so it is not picked up).
const deals = [];
for (const r of rows) {
  if (r.length !== 13) continue;
  if (!/^\d{4}\.\d{2}\.\d{2}/.test(r[0]) || !/^\d+$/.test(r[1])) continue;
  deals.push(r.map(x => x.replace(/;/g, ',').replace(/(\d) (?=\d{3}(\D|$))/g, '$1')).join(';'));
}
// orders table: 11 cells (open time, order, symbol, type, volume, price, S/L, T/P, time, state, comment)
const orders = [];
for (const r of rows) {
  if (r.length !== 11) continue;
  if (!/^\d{4}\.\d{2}\.\d{2}/.test(r[0]) || !/^\d+$/.test(r[1])) continue;
  orders.push(r.map(x => x.replace(/;/g, ',').replace(/(\d) (?=\d{3}(\D|$))/g, '$1')).join(';'));
}
const base = file.replace(/\.html?$/i, '');
fs.writeFileSync(base + '_orders.csv', 'open_time;order;symbol;type;volume;price;sl;tp;time;state;comment\n' + orders.join('\n') + '\n', 'utf8');
fs.writeFileSync(base + '_summary.txt', summary.join('\n'), 'utf8');
fs.writeFileSync(base + '_deals.csv', 'time;deal;symbol;type;direction;volume;price;order;commission;swap;profit;balance;comment\n' + deals.join('\n') + '\n', 'utf8');
console.log('rows=' + rows.length + ' summary_items=' + summary.length + ' deals=' + deals.length + ' orders=' + orders.length);
console.log('wrote ' + path.basename(base) + '_summary.txt and _deals.csv');
