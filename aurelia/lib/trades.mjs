// Closed trades of the account from MT5 deals, joined with what the system ordered (data/orders.jsonl). Prices and results come only from MT5.
import fs from 'node:fs'; import path from 'node:path';
export const HOW = { 0: "qo'lda", 1: "qo'lda", 2: "qo'lda", 3: 'robot (vaqt)', 4: 'SL', 5: 'TP', 6: 'stop out' };
const r2 = x => +x.toFixed(2);
export function readOrders(dir) { try { return fs.readFileSync(path.join(dir, 'orders.jsonl'), 'utf8').trim().split('\n').map(l => JSON.parse(l)); } catch { return []; } }
// which command opened this position: same direction and lot, latest one sent before it and not expired. One position at a time makes this unambiguous.
export const orderOf = (orders, o) => !o ? null : orders.filter(x => x.direction === o.kind && +x.lot === o.lots && x.timestamp <= o.t + 5 && o.t <= x.expiry + 60).at(-1) || null;
// usd is the net result: MT5 profit (spread and slippage are inside it) + commission and swap. slipIn / slipOut: $ of price, plus means worse than planned.
export function trades(deals, orders, magic) {
  const D = (deals || []).filter(d => d.sym === undefined || d.sym === '' || d.sym === 'XAUUSD' || d.kind === 'BALANCE'), pos = new Map(), rows = [];
  for (const d of D) {
    if (d.kind === 'BALANCE') continue; if (d.entry === 'IN') { pos.set(d.pos, d); continue; }
    const o = pos.get(d.pos), m = o?.magic ?? d.magic, w = m === magic ? orderOf(orders, o) : null, side = o?.kind || (d.kind === 'BUY' ? 'SELL' : 'BUY'), k = side === 'BUY' ? 1 : -1, plan = w && (HOW[d.reason] === 'SL' ? +w.sl : HOW[d.reason] === 'TP' ? +w.tp : null), costs = d.costs + (o?.costs || 0);
    rows.push({ t: d.t, opened: o?.t ?? null, strategy: m === magic ? w?.strategy || 'texnik sinov' : null, id: w?.signal_id ?? null, sl: w ? +w.sl : null, tp: w ? +w.tp : null, how: HOW[d.reason] ?? null, side, lots: d.lots, open: o?.price ?? null, close: d.price, usd: r2(d.profit + costs), costs: r2(costs), spread: w?.spread ?? null, slipIn: w && o ? r2((o.price - +w.entry) * k) : null, slipOut: plan ? r2((plan - d.price) * k) : null, order: w, by: m === magic ? 'AURELIA' : m === 0 ? "qo'lda" : 'eski robot' });
  }
  const sum = w => { const r = rows.filter(w), win = r.filter(x => x.usd > 0); return { n: r.length, win: win.length, usd: r2(r.reduce((a, x) => a + x.usd, 0)) }; };
  return { rows, own: sum(r => r.by === 'AURELIA'), all: sum(() => true) };
}
