// The twelve agents. Each run(s) reads the shared board `s` and returns its output; it throws only on a real fault.
import { prepare, STRATEGIES, byId, finish, impulseState, h1Trend, HOURS } from './strategies.mjs';
import { TF, fromRows, slice, atr, structure, fvgs, orderBlocks, levels, sweeps, r2 } from './ta.mjs';
import { COST, FLAT } from './sim.mjs';
export const AGENTS = [
  ['scanner', 'Bozor skaneri'], ['volume', 'Hajm va momentum'], ['structure', 'Bozor tuzilishi (SMC)'], ['research', 'Tadqiqot va backtest'], ['tp', 'Take Profit'],
  ['sizer', 'Lot hisoblovchi'], ['risk', 'Risk nazorati'], ['reviewer', 'Mustaqil tekshiruvchi'], ['executor', 'Ijrochi (simulyatsiya)'], ['stopguard', "Stop qo'riqchisi"], ['logger', 'Jurnal'], ['controller', 'Bosh nazoratchi'],
];
export const OFF = class extends Error {};                    // thrown when the input is missing: the agent is OFFLINE, not broken
const need = (x, m) => { if (!x) throw new OFF(m); return x; };
const med = a => { const b = [...a].filter(Number.isFinite).sort((x, y) => x - y); return b.length ? b[b.length >> 1] : NaN; };
const hhmm = t => new Date(t * 1000).toISOString().slice(11, 16), pts = x => Math.round(Math.abs(x) * 100), word = d => d > 0 ? "yuqoriga" : d < 0 ? "pastga" : "yo'nalishsiz";
const pct = x => (x * 100).toFixed(0) + '%', bucket = usd => usd < 10 ? 'under 1000 points' : usd < 20 ? '1000-2000 points' : 'over 2000 points';

// ---------- 2 Scanner: all timeframes, impulses, BUY and SELL setups separately ----------
function scanner(s) {
  const B = s.snap.bars; for (const t of ['M1', 'M5', 'M15', 'M30', 'H1', 'H4', 'D1']) need(B[t], `${t} shamlari yo'q`);
  const tail = t => B[t][B[t].length - 1][0], m5t = tail('M5'); if (tail('M15') !== m5t - m5t % 900 || tail('H1') !== m5t - m5t % 3600) { if (!s.ctx) throw new OFF('shamlar hali moslashmagan'); }
  else if (s.barT !== m5t) {
    const m5 = fromRows(B.M5); s.ctx = prepare({ M5: slice(m5, 0, m5.n - 1), M15: fromRows(B.M15), H1: fromRows(B.H1), D1: fromRows(B.D1) }); s.i = s.ctx.m5.n - 1; s.T = s.ctx.m5.t[s.i] + 300; s.barT = m5t; s.newBar = true;
    s.view = {}; for (const t in TF) { const b = fromRows(B[t]), c = slice(b, 0, b.n - 1), a = atr(c); s.view[t] = { b: c, a, s: structure(c), atr: a[c.n - 1], rv: b.rv }; }
    const P = Object.fromEntries((s.research?.strategies || []).map(q => [q.id, q])), sec = s.T % 86400;
    if (sec >= HOURS[0] && sec < HOURS[1] && s.live.server_time - s.T < 240) for (const S of STRATEGIES) {
      const q = P[S.id]; if (!q) continue; const g = S.evaluate(s.ctx, s.i, q.params); if (!g) continue; const f = finish(s.ctx, s.i, g, q.params, s.tick); if (!f || s.cands.some(c => c.key === S.id + g.key)) continue;
      s.cands.push({ id: `${S.id}-${s.T}`, key: S.id + g.key, strategy: S.id, name: S.name, dir: f.dir, type: f.type, entry: r2(f.entry), sl: r2(f.sl), tp: r2(f.tp), dist: r2(f.dist), rr: f.rr, level: f.level, why: f.why, T: s.T, expires: s.T + (f.type === 'limit' ? f.expiry * 60 : 300), tf: 'M5/M15, trend H1', state: 'yangi' });
    }
  }
  s.newBar = !!s.newBar; const c = s.ctx, sec = s.live.server_time; s.cands = s.cands.filter(q => sec < q.expires);
  const tfs = Object.fromEntries(Object.entries(s.view).map(([t, v]) => { const n = v.b.n - 1, k = Math.max(0, n - 10); return [t, { trend: v.s.trend[n], atr: r2(v.atr), move10: r2(v.b.c[n] - v.b.c[k]), close: v.b.c[n] }]; }));
  const imp = []; for (let i = Math.max(300, s.i - 287); i <= s.i; i++) { const m = impulseState(c, i, 2.5); if (m.fresh) imp.push({ dir: m.dir, from: m.from, to: m.to, t0: m.t0, t: c.m5.t[i] + 300 }); else if (imp.length && m.dir === imp[imp.length - 1].dir && (m.to - imp[imp.length - 1].to) * m.dir > 0) Object.assign(imp[imp.length - 1], { to: m.to, t: c.m5.t[i] + 300 }); }
  const px = s.tick.bid, out = imp.map(m => { const len = Math.abs(m.to - m.from), i0 = c.m5.t.findIndex(t => t >= m.t); let deep = px; if (i0 >= 0) for (let k = i0; k <= s.i; k++) deep = m.dir > 0 ? Math.min(deep, c.m5.l[k]) : Math.max(deep, c.m5.h[k]); return { dir: m.dir, from: r2(m.from), to: r2(m.to), points: pts(len), start: m.t0, end: m.t, back: r2((m.to - deep) * m.dir / len), cancel: r2(m.from) }; }).reverse();
  s.impulses = out; const up = s.cands.filter(q => q.dir > 0), dn = s.cands.filter(q => q.dir < 0);
  return { say: `H4 ${word(tfs.H4.trend)}, H1 ${word(tfs.H1.trend)}, M15 ${word(tfs.M15.trend)}. Setup: BUY ${up.length}, SELL ${dn.length}. 24 soatda ${out.length} ta impuls.`, vote: Math.sign(tfs.H1.trend + tfs.H4.trend), tfs, buy: up.map(q => q.id), sell: dn.map(q => q.id), impulses: out.slice(0, 8), lastBar: s.T };
}
// ---------- 3 Volume & momentum ----------
function volume(s) {
  const v = need(s.view, "skaner ma'lumoti yo'q").M5, b = v.b, n = b.n - 1; let avg = 0; for (let k = n - 20; k < n; k++) avg += b.v[k] / 20;
  const ratio = b.v[n] / avg, h = Math.max(...b.h.slice(n - 11, n + 1)), l = Math.min(...b.l.slice(n - 11, n + 1)), up = b.c[n] - l, dn = h - b.c[n], a15 = s.view.M15.atr, strength = r2((up > dn ? up : -dn) / a15);
  const q = s.view.M15, x = q.b, j = x.n - 1, mom = k => x.c[k] - x.c[k - 10]; let div = 0;                // price makes a new swing extreme with weaker momentum
  const hi = q.s.shI[j], lo = q.s.slI[j]; if (hi > 10 && j - hi < 60 && x.h[j] > x.h[hi] && mom(j) < mom(hi)) div = -1; if (lo > 10 && j - lo < 60 && x.l[j] < x.l[lo] && mom(j) > mom(lo)) div = 1;
  let H = -1e9, L = 1e9; for (let k = j - 8; k < j; k++) { H = Math.max(H, x.h[k]); L = Math.min(L, x.l[k]); } const brk = x.c[j] > H ? 1 : x.c[j] < L ? -1 : 0; let va = 0; for (let k = j - 20; k < j; k++) va += x.v[k] / 20; const vr = x.v[j] / va;
  const R = s.rates?.breakoutFake, f = R?.[vr < 1 ? 'volume below average' : vr < 1.5 ? 'volume 1-1.5x' : 'volume over 1.5x'] || null;
  return { say: `Tik hajmi o'rtachadan ${ratio.toFixed(1)}x, impuls kuchi ${strength} ATR.` + (div ? ` Divergensiya: ${div > 0 ? 'pastda' : 'tepada'}.` : ''), vote: Math.abs(strength) >= 1.5 ? Math.sign(strength) : 0, ratio: r2(ratio), tickVolume: b.v[n], realVolume: v.rv > 0 ? 'mavjud' : "broker bermaydi", strength, divergence: div, breakout: { dir: brk, volume: r2(vr), fake: f ? { p: f.p, n: f.n } : null } };
}
// ---------- 4 Structure / SMC ----------
function smc(s) {
  need(s.view, "skaner ma'lumoti yo'q"); const px = s.tick.bid, out = {};
  for (const t of ['D1', 'H4', 'H1', 'M15', 'M5']) {
    const { b, a, s: q, atr: A } = s.view[t], n = b.n - 1; let e = n; while (e > 0 && !q.ev[e]) e--;
    const hi = q.sh[n], lo = q.sl[n], pos = hi > lo ? (px - lo) / (hi - lo) : null, up = q.shI[n] > q.slI[n];
    out[t] = { trend: q.trend[n], event: q.ev[e] ? { type: Math.abs(q.ev[e]) === 1 ? 'BOS' : 'CHOCH', dir: Math.sign(q.ev[e]), level: q.lvl[e], t: b.t[e] + TF[t] } : null, high: hi, low: lo, zone: pos === null ? null : pos > 0.5 ? 'premium' : 'discount', pos: pos === null ? null : r2(pos),
      fib: hi > lo ? [0.382, 0.5, 0.618].map(f => ({ f, price: r2(up ? hi - f * (hi - lo) : lo + f * (hi - lo)) })) : [], fvg: fvgs(b, a, 3), ob: orderBlocks(b, q, 2), levels: levels(b, q, A, px, 6), sweeps: sweeps(b, q, 24).slice(-3) };
  }
  const e = out.M15.event, sw = out.M15.sweeps.at(-1);
  return { say: `M15: ${e ? `${e.type} ${word(e.dir)} ${e.level.toFixed(2)}` : 'tuzilish yo\'q'}, narx ${out.H1.zone || '-'} zonada (H1).` + (sw ? ` Likvidlik ${sw.level.toFixed(2)} da olingan (${hhmm(sw.t)} server).` : ''), vote: Math.sign(out.H1.trend + out.M15.trend), tf: out };
}
// ---------- 11 Research: which strategies are allowed ----------
function research(s) {
  const R = need(s.research, "research.json yo'q, avval tadqiqotni ishga tushiring"); s.approved = {}; s.observed = {};
  const rows = R.strategies.map(q => { const g = Object.values(q.gate), ok = g.filter(Boolean).length, rp = s.replay?.[q.id]; const pass = g.every(Boolean) && !!rp && rp.mt5Usd > 0; s.approved[q.id] = pass; s.observed[q.id] = pass || ok >= s.cfg.observeMinGates; return { id: q.id, name: q.name, gates: ok, of: g.length, failed: Object.entries(q.gate).filter(x => !x[1]).map(x => x[0]), pass, observed: s.observed[q.id], replay: rp || null, OOS: q.OOS, VALID: q.VALID, TRAIN: q.TRAIN, WF: q.walkForward, mc: q.monteCarlo, params: q.params }; });
  const n = rows.filter(r => r.pass).length; return { say: `${rows.length} strategiyadan ${n} tasi hamma sinovdan o'tgan. Kuzatuvda: ${rows.filter(r => r.observed && !r.pass).map(r => r.id).join(', ') || "yo'q"}.`, passed: n, rows, made: R.made, from: R.from, to: R.to, minutes: R.minutes, source: R.source };
}
// ---------- 9 Take profit ----------
function takeProfit(s) {
  for (const c of s.cands) { const m = c.rr >= 3 ? [1, 2, c.rr] : [c.rr / 3, c.rr * 2 / 3, c.rr]; c.tps = m.map(x => ({ r: r2(x), price: r2(c.entry + c.dir * x * c.dist) })); c.rrNet = r2((c.rr * c.dist - COST.commission) / (c.dist + COST.slip + COST.commission)); }
  const P = s.paper.s.open.filter(o => o.state === 'OPEN').map(o => ({ id: o.id, r: r2(((o.dir > 0 ? s.tick.bid : s.tick.ask) - o.fill) * o.dir / o.dist) }));
  return { say: s.cands.length ? `${s.cands.length} ta setup uchun TP1–TP3 hisoblandi.` : "Hozir maqsad qo'yiladigan setup yo'q.", rule: "Butun lot TP3 gacha. Breakeven, trailing va bo'lib yopish sinovda natijani yaxshilamadi, shuning uchun o'chiq.", open: P };
}
// ---------- 6 Position sizer ----------
function sizer(s) {
  const y = s.live.symbol, bal = s.live.account.balance, usd = Math.min(bal * s.cfg.riskPct / 100, s.cfg.maxRiskUsd), spread = s.tick.ask - s.tick.bid;
  for (const c of s.cands) { const per = y.contract * (c.dist + spread + 2 * COST.slip), raw = usd / per, lots = Math.min(s.cfg.maxLot, Math.floor(raw / y.vol_step + 1e-9) * y.vol_step); c.lots = r2(lots); c.riskUsd = r2(lots * per); c.riskPct = r2(lots * per / bal * 100); c.minRisk = r2(y.vol_min * per); }
  return { say: `Bir savdoga eng ko'pi ${usd.toFixed(2)} $ (${s.cfg.riskPct}% dan ${bal.toFixed(2)} $).`, limitUsd: r2(usd), balance: bal, maxDistance001: r2(usd / (y.contract * y.vol_min) - spread - 2 * COST.slip) };
}
// ---------- 5 Risk check: deterministic gates, cannot be skipped ----------
const FED = /FOMC|Fed |Nonfarm|CPI|Core PCE|GDP|Powell/i;
function risk(s) {
  const L = s.live, k = s.tick, now = L.server_time, C = s.cfg, g = [], add = (id, name, ok, value, limit) => g.push({ id, name, ok: !!ok, value: String(value), limit: String(limit) });
  const spread = r2(k.ask - k.bid), sec = now % 86400, v = s.view?.M5, a = v ? v.atr : NaN, am = v ? med(v.a) : NaN, n = v ? v.b.n - 1 : 0, vm = v ? med(v.b.v) : NaN, tickAge = Math.round(now - k.t), lastC = s.snap.bars.M1?.at(-1)?.[4];
  add('bridge', "Ma'lumot yangi", s.bridgeAge <= C.bridgeStaleSec, `${s.bridgeAge.toFixed(0)} s`, `≤ ${C.bridgeStaleSec} s`); add('connected', 'MT5 serverga ulangan', L.connected, L.connected ? 'ha' : "yo'q", 'ha');
  add('demo', 'Hisob DEMO', L.account.mode === 'DEMO', L.account.mode, 'DEMO'); add('kill', "Favqulodda to'xtatish o'chiq", !s.killed, s.killed ? 'YOQILGAN' : "o'chiq", "o'chiq");
  add('session', 'Bozor ochiq', L.symbol.in_session && L.symbol.trade_mode === 4, L.symbol.in_session ? 'ochiq' : 'yopiq', 'ochiq'); add('tick', 'Narx yangi', tickAge <= C.tickStaleSec, `${tickAge} s`, `≤ ${C.tickStaleSec} s`);
  add('sane', "Narx mantiqli", k.bid > 0 && k.ask > k.bid && Math.abs(k.bid - lastC) <= Math.max(3, 5 * (s.view?.M1.atr || 1)), `${k.bid.toFixed(2)} / ${k.ask.toFixed(2)}`, 'M1 ga yaqin'); add('spread', 'Spred', spread <= C.maxSpread, `${spread.toFixed(2)} $`, `≤ ${C.maxSpread.toFixed(2)} $`);
  add('hours', 'Savdo soatlari', sec >= HOURS[0] && sec < HOURS[1], hhmm(now) + ' server', '03:00–21:00'); add('volatility', "Volatillik me'yorda", a <= 4 * am && a >= 0.25 * am, `${(a / am).toFixed(1)}x`, '0.25–4x'); add('liquidity', 'Likvidlik (tiklar)', v && v.b.v[n] >= 0.15 * vm, v ? `${(v.b.v[n] / vm).toFixed(1)}x` : '-', '≥ 0.15x');
  const N = s.snap.news, ev = (N?.events || []).filter(e => e.impact === 'HIGH' || FED.test(e.name)), near = ev.find(e => Math.abs(e.t - now) <= C.newsMinutes * 60), next = ev.find(e => e.t > now), fresh = N?.ok && Date.now() / 1000 - N.written < 3600;
  add('news', 'Yangilik xavfi', fresh && !near, !fresh ? "taqvim yo'q" : near ? `${near.name} ${hhmm(near.t)}` : 'toza', `±${C.newsMinutes} daq`);
  const day0 = now - now % 86400, D = (s.snap.deals || []).filter(d => d.t >= day0 && d.kind !== 'BALANCE'), dl = D.reduce((x, d) => x + d.profit + d.costs, 0) + L.positions.reduce((x, p) => x + p.profit, 0), lim = -C.dailyLossPct / 100 * (L.account.balance - D.reduce((x, d) => x + d.profit + d.costs, 0)); add('day', 'Demo kunlik zarar', s.snap.deals && dl > lim, `${dl.toFixed(2)} $`, `> ${lim.toFixed(0)} $`);
  const pd = s.paper.s.closed.filter(o => o.kind === 'paper' && o.closed >= day0).reduce((x, o) => x + o.usd, 0), pl = -C.dailyLossPct / 100 * s.paper.s.balance; add('paperday', 'Simulyatsiya kunlik zarar', pd > pl, `${pd.toFixed(2)} $`, `> ${pl.toFixed(0)} $`);
  s.gates = g; s.market = L.symbol.in_session && tickAge <= C.tickStaleSec;
  for (const c of s.cands) {
    const q = [], ad = (id, name, ok, value, limit) => q.push({ id, name, ok: !!ok, value: String(value), limit: String(limit) }), px = c.dir > 0 ? k.ask : k.bid, run = (px - c.entry) * c.dir;
    ad('approved', 'Strategiya sinovdan o\'tgan', s.approved?.[c.strategy], s.approved?.[c.strategy] ? 'ha' : "yo'q", 'ha'); ad('sl', "Stop Loss to'g'ri", c.sl > 0 && (c.entry - c.sl) * c.dir > 0, c.sl.toFixed(2), 'majburiy'); ad('rr', 'Foyda/zarar', c.rr >= 1 && c.rrNet >= 0.8, `1:${c.rrNet}`, '≥ 1:1, xarajat bilan ≥ 0.8');
    ad('lot', 'Lot va risk', c.lots >= L.symbol.vol_min && c.lots <= C.maxLot && c.riskPct <= C.riskPct + 1e-9, c.lots > 0 ? `${c.lots.toFixed(2)} lot, ${c.riskUsd.toFixed(2)} $` : `0.01 lot ham ${c.minRisk.toFixed(2)} $`, `≤ ${C.riskPct}%`); ad('late', "Narx qochib ketmagan", c.type === 'limit' ? (px - c.sl) * c.dir > 0 : run < 0.25 * c.dist && run > -0.5 * c.dist, `${run.toFixed(2)} $`, c.type === 'limit' ? 'SL dan narida' : `< ${(0.25 * c.dist).toFixed(2)} $`);
    c.gates = q; c.blocks = [...g, ...q].filter(x => !x.ok).map(x => x.name + ': ' + x.value); c.riskOk = c.blocks.length === 0; c.testOk = [...g, ...q].every(x => x.ok || x.id === 'approved');
  }
  const bad = g.filter(x => !x.ok); return { say: bad.length ? `Yangi savdo yopiq: ${bad.map(x => x.name).join(', ')}.` : "Umumiy risk filtrlari ochiq.", open: !bad.length, gates: g, spread, tickAge, news: next ? { name: next.name, t: next.t } : null, dayPnl: r2(dl), atrRatio: r2(a / am) };
}
// ---------- 12 Independent reviewer: recomputes from raw data with its own arithmetic ----------
function reviewer(s) {
  const B = s.snap.bars, m1 = need(B.M1, "M1 yo'q"), m5 = need(B.M5, "M5 yo'q"), f = []; let cmp = 0, bad = 0;
  const g = new Map(); for (const r of m1.slice(0, -1)) { const k = r[0] - r[0] % 300, q = g.get(k); if (q) { q.h = Math.max(q.h, r[2]); q.l = Math.min(q.l, r[3]); q.c = r[4]; q.n++; } else g.set(k, { h: r[2], l: r[3], c: r[4], n: 1 }); }
  for (const r of m5.slice(-60, -1)) { const q = g.get(r[0]); if (!q || q.n !== 5) continue; cmp++; if (Math.abs(q.h - r[2]) > 0.011 || Math.abs(q.l - r[3]) > 0.011 || Math.abs(q.c - r[4]) > 0.011) bad++; }
  if (bad > 0) f.push(`M1 va M5 mos emas (${bad}/${cmp})`); for (const t in B) for (let i = 1; i < B[t].length; i++) if (B[t][i][0] <= B[t][i - 1][0] || B[t][i][2] < B[t][i][3]) { f.push(`${t} shamlari buzilgan`); break; }
  const y = s.live.symbol;
  for (const c of s.cands) {
    const e = [], loss = c.dist / y.tick_size * y.tick_value * c.lots, raw = [...m5.slice(-600), ...B.M15.slice(-300), ...B.D1.slice(-12)]; let tr = 0; for (let i = B.M15.length - 15; i < B.M15.length - 1; i++) tr += Math.max(B.M15[i][2], B.M15[i - 1][4]) - Math.min(B.M15[i][3], B.M15[i - 1][4]); tr /= 14;
    if (!m5.some(r => r[0] === c.T - 300) || !m5.some(r => r[0] >= c.T)) e.push('signal shami yopilmagan'); if (!raw.some(r => Math.abs(r[2] - c.level) < 0.011 || Math.abs(r[3] - c.level) < 0.011)) e.push('daraja shamlarda topilmadi');
    if ((c.sl - c.entry) * c.dir >= 0 || (c.tp - c.entry) * c.dir <= 0) e.push("SL yoki TP noto'g'ri tomonda"); if (Math.abs(Math.abs(c.entry - c.sl) - c.dist) > 0.03) e.push('SL masofasi mos emas'); if (c.dist > 7 * tr) e.push('SL juda uzoq');
    if (c.lots > 0 && loss > s.live.account.balance * s.cfg.riskPct / 100 + 0.01) e.push(`risk ${loss.toFixed(2)} $ chegaradan yuqori`); if (Math.abs(Math.abs(c.tp - c.entry) / c.dist - c.rr) > 0.05) e.push('R/R mos emas'); if (!c.gates || c.gates.length < 5 || s.gates.length < 14) e.push("risk tekshiruvi to'liq emas");
    c.review = e; c.reviewOk = !e.length && !f.length;
  }
  s.reviewFault = f; return { say: f.length ? `Ma'lumotda xato: ${f.join('; ')}.` : `M1 va M5 ${cmp} ta shamda mos.` + (s.cands.length ? ` ${s.cands.filter(c => c.reviewOk).length}/${s.cands.length} setup tasdiqlandi.` : ''), checked: cmp, mismatches: bad, faults: f };
}
// ---------- 7 Executor: simulated orders only ----------
function executor(s) {
  const ev = s.paper.step(s.snap.bars.M1 || [], { bid: s.tick.bid, ask: s.tick.ask, t: s.live.server_time }, s.tick.ask - s.tick.bid); s.events.push(...ev.map(e => ({ kind: 'paper', text: paperText(e) })));
  const busy = () => s.paper.s.open.filter(o => o.kind === 'paper').length;
  const down = AGENTS.filter(([id]) => id !== 'executor' && s.status[id] && s.status[id].status !== 'ONLINE').map(x => x[1]);        // later agents: their state from the previous second
  for (const c of s.cands) {
    if (c.done) continue; const watch = s.observed?.[c.strategy], ok = c.testOk && c.reviewOk && !down.length;                     // observed strategies may trade in simulation; everything else becomes a shadow record
    if (!(s.live.symbol.in_session && s.bridgeAge <= s.cfg.bridgeStaleSec)) continue; const kind = watch && ok && busy() < s.cfg.maxPaperPositions ? 'paper' : 'shadow';
    const o = s.paper.add(c, kind, kind === 'paper' ? c.lots : 0.01, [...c.blocks, ...(c.review || []), ...down.map(x => 'Agent ishlamayapti: ' + x)]); c.done = kind; if (o) s.events.push({ kind: 'setup', text: `${c.strategy} ${c.dir > 0 ? 'BUY' : 'SELL'} ${c.entry.toFixed(2)} SL ${c.sl.toFixed(2)} TP ${c.tp.toFixed(2)}: ${kind === 'paper' ? 'simulyatsiyaga olindi' : 'bloklandi (' + (c.blocks[0] || 'kuzatuvda emas') + ')'}` });
    if (o && c.lots > 0 && s.askBroker) c.checkId = s.askBroker(c);
  }
  const r = s.snap.reply; return { say: `Real buyruq yuborilmaydi. Simulyatsiyada ${busy()} ta ochiq yoki kutilayotgan savdo.`, mode: 'SIMULYATSIYA', demoExecution: s.live.demo_execution ? 'OCHIQ' : 'QULFLANGAN', brokerCheck: r ? { status: r.status, retcode: r.retcode, comment: r.comment, at: r.at } : null };
}
const paperText = ({ type, o }) => `${o.kind === 'paper' ? 'Simulyatsiya' : 'Soya'}: ${o.strategy} ${o.dir > 0 ? 'BUY' : 'SELL'} ` + (type === 'opened' ? `${o.fill.toFixed(2)} da ochildi` : type === 'expired' ? 'order muddati tugadi' : `${o.exit.toFixed(2)} da yopildi, ${o.usd >= 0 ? '+' : ''}${o.usd.toFixed(2)} $ (${o.r}R)`);
// ---------- 8 Stop guard ----------
function stopGuard(s) {
  const naked = s.live.positions.filter(p => !(p.sl > 0)), P = s.paper.s.open.filter(o => o.state === 'OPEN'), open = s.live.positions.map(p => ({ side: p.side, lots: p.lots, sl: p.sl, riskUsd: p.sl > 0 ? r2((p.side === 'BUY' ? s.tick.bid - p.sl : p.sl - s.tick.ask) * p.lots * s.live.symbol.contract) : null }));
  const lim = s.gates.filter(g => (g.id === 'day' || g.id === 'paperday') && !g.ok); s.stopNew = lim.length > 0 || s.killed;
  return { say: naked.length ? `DIQQAT: ${naked.length} ta demo savdoda Stop Loss yo'q!` : s.live.positions.length ? `${s.live.positions.length} ta demo savdoning hammasida SL bor.` : "Demo hisobda ochiq savdo yo'q.", naked: naked.length, stopNew: s.stopNew, positions: open, paperStops: P.map(o => ({ id: o.id, sl: o.sl })) };
}
export function effectiveness(S) {
  const by = {}; for (const o of S.closed) if (o.how !== 'expired') for (const b of o.blocked) { const k = b.split(':')[0], q = by[k] || (by[k] = { n: 0, r: 0 }); q.n++; q.r = r2(q.r + o.r); }
  const P = S.closed.filter(o => o.kind === 'paper' && o.how !== 'expired'), w = P.filter(o => o.usd > 0), st = {}; for (const o of S.closed) if (o.how !== 'expired') { const q = st[o.strategy] || (st[o.strategy] = { n: 0, win: 0, r: 0 }); q.n++; q.r = r2(q.r + o.r); if (o.r > 0) q.win++; }
  return { filters: by, strategies: st, paper: { n: P.length, win: w.length, usd: r2(P.reduce((a, o) => a + o.usd, 0)) }, losses: P.filter(o => o.usd < 0).slice(-5).reverse() };
}
function logger(s) { const e = effectiveness(s.paper.s); s.logBars += s.newBar ? 1 : 0; return { say: `Shu ishga tushishda ${s.logBars} ta tahlil yozildi. Simulyatsiya: ${e.paper.n} savdo, ${e.paper.usd.toFixed(2)} $.`, file: s.logFile, ...e }; }

// Why a strong move gave no trade
export function explainImpulse(m, s) {
  const b = bucket(m.points / 100), q = s.rates?.impulseContinues?.[b], sec = m.end % 86400, I = s.research?.strategies.find(x => x.id === 'IMPULSE'); let why, filter;
  if (sec < HOURS[0] || sec >= HOURS[1]) { filter = 'Savdo soatlari'; why = 'impuls 03:00–21:00 dan tashqarida tugadi'; } else if (m.back < 0.382) { filter = 'Quvmaslik qoidasi'; why = `narx hali ${pct(Math.max(0, m.back))} qaytdi, kirish uchun kamida 38% kerak`; }
  else if (m.back >= 1) { filter = 'Bekor bo\'lgan'; why = 'narx impuls boshlangan joyga qaytib ketdi'; } else { filter = 'Strategiya sinovi'; why = `narx ${pct(m.back)} qaytdi, lekin impuls strategiyasi sinovdan o'tmagan` + (I ? ` (walk-forward PF ${I.walkForward.pf.toFixed(2)})` : ''); }
  return { ...m, filter, why, continueP: q ? q.p : null, continueN: q ? q.n : null };
}
// ---------- 1 Controller: deterministic final decision ----------
function controller(s) {
  const down = AGENTS.filter(([id]) => id !== 'controller' && s.status[id]?.status !== 'ONLINE').map(x => x[1]), V = [['scanner', s.out.scanner?.vote], ['volume', s.out.volume?.vote], ['structure', s.out.structure?.vote]];
  for (const c of s.cands) { const adv = V.map(([k, v]) => ({ agent: k, vote: v === undefined ? null : v * c.dir })), hard = [['scanner', true], ['tp', !!c.tps], ['sizer', c.lots > 0], ['risk', c.riskOk], ['reviewer', c.reviewOk], ['research', s.approved?.[c.strategy]], ['stopguard', !s.stopNew]]; c.consensus = { yes: hard.filter(x => x[1]).length, of: hard.length, no: hard.filter(x => !x[1]).map(x => x[0]), advice: adv }; c.final = !down.length && hard.every(x => x[1]); }
  const best = s.cands.filter(c => c.final).sort((a, b) => b.T - a.T)[0], near = [...s.cands].sort((a, b) => a.blocks.length - b.blocks.length || b.T - a.T)[0]; let reason = [];
  if (!best) { if (down.length) reason.push('Agent ishlamayapti: ' + down.join(', ')); reason.push(...(s.gates || []).filter(g => !g.ok).map(g => `${g.name}: ${g.value} (kerak: ${g.limit})`)); if (near) reason.push(...near.gates.filter(g => !g.ok).map(g => `${near.strategy}, ${g.name}: ${g.value}`), ...near.review); else reason.push(`9 strategiyadan birortasi ${hhmm(s.T || 0)} server shamida setup topmadi`); }
  s.decision = { action: best ? (best.dir > 0 ? 'BUY' : 'SELL') : 'NO TRADE', signal: best || null, candidate: best ? null : near || null, reason, at: s.live.server_time };
  return { say: best ? `${s.decision.action}: ${best.strategy}, ${best.consensus.yes}/${best.consensus.of} agent rozi.` : `NO TRADE. ${reason[0] || ''}`, action: s.decision.action };
}
export const RUN = { scanner, volume, structure: smc, research, tp: takeProfit, sizer, risk, reviewer, executor, stopguard: stopGuard, logger, controller };

// one pass of the whole floor; a failing agent never stops the others and always ends in NO TRADE
export function cycle(s) {
  s.events = []; s.newBar = false; s.out = s.out || {}; s.status = s.status || {}; const L = s.snap.live;
  s.bridgeAge = L ? Date.now() / 1000 - L.gmt : Infinity; s.live = L; s.tick = L?.tick?.ok ? { bid: L.tick.bid, ask: L.tick.ask, t: L.tick.time_msc / 1000 } : null;
  for (const [id, name] of AGENTS) {
    const t0 = performance.now(); let st;
    try { if (id !== 'research') { if (!L || !s.tick) throw new OFF("MT5 ma'lumoti yo'q"); if (s.bridgeAge > s.cfg.bridgeStaleSec) throw new OFF(`MT5 ma'lumoti ${s.bridgeAge > 1e6 ? '' : Math.round(s.bridgeAge) + ' soniyadan beri '}yangilanmayapti`); } if (s.inject === id) throw new Error('sinov xatosi'); s.out[id] = RUN[id](s); st = { status: 'ONLINE', say: s.out[id].say }; }
    catch (e) { st = { status: e instanceof OFF ? 'OFFLINE' : 'ERROR', say: e.message }; if (!(e instanceof OFF)) st.stack = String(e.stack).split('\n')[1]?.trim(); delete s.out[id]; if (id === 'scanner') { s.cands = []; } if (id === 'risk') { s.gates = []; for (const c of s.cands) { c.riskOk = c.testOk = false; c.blocks = ['Risk agenti ishlamayapti']; c.gates = c.gates || []; } } if (id === 'reviewer') for (const c of s.cands) { c.reviewOk = false; c.review = ['Tekshiruvchi ishlamayapti']; } if (id === 'stopguard') s.stopNew = true; if (id === 'research') { s.approved = {}; s.observed = {}; } }
    const old = s.status[id]?.status; if (old && old !== st.status) s.events.push({ kind: st.status === 'ONLINE' ? 'ok' : 'alarm', text: `${name}: ${old} → ${st.status}${st.status === 'ONLINE' ? '' : ' (' + st.say + ')'}` });
    s.status[id] = { id, name, ...st, ms: +(performance.now() - t0).toFixed(1), at: Date.now() };
  }
  if (s.status.controller.status !== 'ONLINE') s.decision = { action: 'NO TRADE', signal: null, candidate: null, reason: [s.status.controller.say], at: L?.server_time || 0 };
  return s;
}
