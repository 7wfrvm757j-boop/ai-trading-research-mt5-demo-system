// Live check of the MT5 bridge: the broker validates orders (OrderCheck, nothing is sent) and the "send" command must be refused.
import fs from 'node:fs'; import path from 'node:path';
const dir = process.env.AURELIA_DIR || path.join(process.env.APPDATA, 'MetaQuotes', 'Terminal', 'Common', 'Files', 'AURELIA'), read = f => JSON.parse(fs.readFileSync(path.join(dir, f), 'utf8')), sleep = ms => new Promise(r => setTimeout(r, ms));
const live = read('live.json'), px = live.tick.bid, end = live.server_time + 7200, f = x => x.toFixed(2);
if (live.demo_execution) { console.log('demo execution is ON, stopping: this test is only for the locked state'); process.exit(1); }
const before = [live.orders.length, live.positions.length];
const cases = [
  ['valid SELL limit', 'check', 'SELL', 'limit', f(px + 30), f(px + 40), f(px + 10), '0.01', 'CHECK_OK'], ['valid BUY market', 'check', 'BUY', 'market', '0', f(px - 12), f(px + 24), '0.01', 'CHECK_OK'],
  ['no stop loss', 'check', 'BUY', 'market', '0', '0', '0', '0.01', 'REFUSED'], ['stop on the wrong side', 'check', 'BUY', 'market', '0', f(px + 12), '0', '0.01', 'REFUSED'],
  ['risk above 25 USD', 'check', 'BUY', 'market', '0', f(px - 60), '0', '0.10', 'REFUSED'], ['lot above 0.10', 'check', 'SELL', 'market', '0', f(px + 1), f(px - 2), '5.00', 'REFUSED'],
  ['send while locked', 'send', 'BUY', 'limit', '1000.00', '990.00', '1020.00', '0.01', 'REFUSED'],
];
let ok = 0;
for (const [name, cmd, side, type, price, sl, tp, lots, want] of cases) {
  const id = 't' + Date.now(); fs.writeFileSync(path.join(dir, 'cmd.tmp'), [id, cmd, side, type, price, sl, tp, lots, end].join(';')); fs.renameSync(path.join(dir, 'cmd.tmp'), path.join(dir, 'cmd.txt'));
  let r = null; for (let i = 0; i < 20; i++) { await sleep(250); try { r = read('reply.json'); if (r.id === id) break; } catch { } r = null; }
  const good = r?.status === want; if (good) ok++; console.log(`${good ? 'PASS' : 'FAIL'}  ${name}: ${r ? `${r.status} ${r.why || ''} ${r.comment || ''}` : 'no answer'}`);
}
await sleep(800); const l = read('live.json'), same = l.orders.length === before[0] && l.positions.length === before[1];
console.log(`${ok}/${cases.length} as expected. Orders and positions unchanged: ${same}`); process.exit(ok === cases.length && same ? 0 : 1);
