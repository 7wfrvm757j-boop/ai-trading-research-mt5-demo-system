// Twelve analysts. Each reads the same frozen snapshot and returns its own conclusion, evidence and reason. They are calculation modules, not twelve language models.
// stance: BUY | SELL | NEUTRAL (direction) or BLOCK (no new trade)
import { fromRows, slice, atr, ema, structure, levels, sweeps, r2 } from './ta.mjs'; import { prepare, STRATEGIES, finish, impulseState, HOURS } from './strategies.mjs'; import { integrity, tradeMath, lotFor, atrRaw } from './verify.mjs'; import { signalId } from './command.mjs'; import { MOMENTUM, episodes } from './momentum.mjs';
export const AGENTS = [['scanner', 'Market Scanner'], ['trend', 'Trend Analyst'], ['structure', 'Market Structure'], ['levels', 'Support/Resistance'], ['liquidity', 'Liquidity Analyst'], ['momentum', 'Momentum Analyst'], ['volatility', 'Volatility Analyst'], ['volume', 'Volume Analyst'], ['news', 'News/Risk Analyst'], ['strategy', 'Strategy Analyst'], ['risk', 'Risk Manager'], ['reviewer', 'Independent Reviewer']];
export const DIRECTIONAL = ['scanner', 'trend', 'structure', 'levels', 'liquidity', 'momentum'];
const hm = t => new Date(t * 1000).toISOString().slice(11, 16), p2 = x => x.toFixed(2), side = d => d > 0 ? 'BUY' : d < 0 ? 'SELL' : 'NEUTRAL', word = d => d > 0 ? 'yuqoriga' : d < 0 ? 'pastga' : "yo'nalishsiz";
const med = a => { const b = [...a].filter(Number.isFinite).sort((x, y) => x - y); return b.length ? b[b.length >> 1] : NaN; };
const LIST = [...STRATEGIES, MOMENTUM];
const cached = new WeakMap();                                // indicator work on closed bars, once per snapshot
function view(s, t) { let m = cached.get(s); if (!m) cached.set(s, m = {}); if (m[t]) return m[t]; const all = fromRows(s.bars[t]), b = slice(all, 0, all.n - 1); return (m[t] = { b, n: b.n - 1, a: atr(b), s: structure(b), e20: ema(b, 20), e50: ema(b, 50), form: s.bars[t].at(-1) }); }
const rsi = b => { let g = 0, l = 0; for (let i = 1; i < b.n; i++) { const d = b.c[i] - b.c[i - 1], k = i <= 14 ? i : 14; g += (Math.max(d, 0) - g) / k; l += (Math.max(-d, 0) - l) / k; } return l ? 100 - 100 / (1 + g / l) : 100; };

function scanner(s, e) {
  const d = s.bars.D1.at(-1), D = view(s, 'D1'), mv = s.bid - d[1], aD = D.a[D.n], pos = (s.bid - d[3]) / Math.max(0.01, d[2] - d[3]), m5 = view(s, 'M5'), c = prepare({ M5: m5.b, M15: fromRows(s.bars.M15), H1: fromRows(s.bars.H1), D1: fromRows(s.bars.D1) });
  const K = e?.tests?.find(t => t.id === 'MOMENTUM')?.params.K ?? 2, mo = episodes(c, K, s.time - s.time % 86400), acc = mo.filter(x => x.accepted), lm = acc.at(-1);
  const im = []; for (let i = Math.max(300, m5.n - 287); i <= m5.n; i++) { const q = impulseState(c, i, 2.5); if (q.fresh) im.push(q); } const big = Math.abs(mv) >= 0.4 * aD;
  return { stance: big ? side(mv) : 'NEUTRAL', summary: `Kun ochilishidan ${mv >= 0 ? '+' : ''}${mv.toFixed(1)} $, narx kunlik diapazonning ${(pos * 100).toFixed(0)}% balandligida.`, evidence: [`Bid ${p2(s.bid)}, ask ${p2(s.ask)}, tik yoshi ${s.tickAge.toFixed(1)} s`, `Kun: ochilish ${p2(d[1])}, tepa ${p2(d[2])}, past ${p2(d[3])}`, `24 soatda ${im.length} ta impuls` + (im.length ? `, oxirgisi ${word(im.at(-1).dir)}` : ''), `M5 momentum skaneri (1000–2000 punkt): bugun ${acc.length} ta impuls, ${mo.length - acc.length} ta harakat rad etilgan` + (lm ? `; oxirgisi ${hm(lm.first)} server ${word(lm.dir)} ${lm.points} punkt, ${lm.note}` : '')], reason: big ? `Kunlik harakat D1 ATR ning 40% idan katta (${p2(aD)} $)` : 'Kunlik harakat kichik, yo\'nalish bermaydi', data: { dayMove: r2(mv), dayPos: r2(pos), impulses: im.length, momentum: { K, list: mo } } };
}
function trend(s) {
  const o = {}, ev = []; for (const t of ['H4', 'H1', 'M15', 'M5']) { const v = view(s, t), n = v.n, q = v.s.trend[n], e = Math.sign(v.e20[n] - v.e50[n]), p = Math.sign(v.b.c[n] - v.e50[n]); o[t] = q === e && e === p ? q : 0; ev.push(`${t}: ${o[t] > 0 ? 'bullish' : o[t] < 0 ? 'bearish' : 'sideways'} (tuzilish ${word(q)}, EMA20 ${p2(v.e20[n])}, EMA50 ${p2(v.e50[n])})`); }
  const d = o.H4 === o.H1 ? o.H1 : 0; return { stance: side(d), summary: `H4 ${word(o.H4)}, H1 ${word(o.H1)}, M15 ${word(o.M15)}, M5 ${word(o.M5)}.`, evidence: ev, reason: d ? 'H4 va H1 bir tomonda' : "H4 va H1 bir xil emas, trend yo'q", data: o };
}
function market(s) {
  const o = {}, ev = []; for (const t of ['H1', 'M15', 'M5']) { const v = view(s, t); let e = v.n; while (e > 0 && !v.s.ev[e]) e--; const x = v.s.ev[e]; o[t] = { trend: v.s.trend[v.n], kind: Math.abs(x) === 1 ? 'BOS' : 'CHOCH', dir: Math.sign(x), level: r2(v.s.lvl[e]), high: v.s.sh[v.n], low: v.s.sl[v.n] }; ev.push(`${t}: ${o[t].kind} ${word(o[t].dir)} ${p2(o[t].level)}, swing tepa ${p2(o[t].high)}, past ${p2(o[t].low)}`); }
  const d = o.M15.trend === o.M5.trend ? o.M15.trend : 0; return { stance: side(d), summary: `M15 ${o.M15.kind} ${word(o.M15.dir)}, M5 ${o.M5.kind} ${word(o.M5.dir)}.`, evidence: ev, reason: d ? 'M15 va M5 tuzilishi bir tomonda' : 'M15 va M5 tuzilishi qarama-qarshi', data: o };
}
function supports(s) {
  const z = []; for (const [t, w] of [['H4', 3], ['H1', 2], ['M15', 1]]) { const v = view(s, t); for (const q of levels(v.b, v.s, v.a[v.n], s.bid, 6)) z.push({ price: r2(q.price), touches: q.touches, tf: t, w }); }
  const D = view(s, 'D1').b, y = D.n - 1; z.push({ price: D.h[y], touches: 1, tf: 'Kechagi tepa', w: 2 }, { price: D.l[y], touches: 1, tf: 'Kechagi past', w: 2 }); const a = view(s, 'M15').a[view(s, 'M15').n];
  const up = z.filter(q => q.price > s.bid).sort((p, q) => p.price - q.price), dn = z.filter(q => q.price <= s.bid).sort((p, q) => q.price - p.price), near = q => q && Math.abs(q.price - s.bid) <= 0.5 * a, d = near(dn[0]) && !near(up[0]) ? 1 : near(up[0]) && !near(dn[0]) ? -1 : 0, t = q => `${p2(q.price)} (${q.tf}, ${q.touches} tegish)`;
  return { stance: side(d), summary: `Yaqin support ${dn[0] ? p2(dn[0].price) : '-'}, resistance ${up[0] ? p2(up[0].price) : '-'}.`, evidence: ['Resistance: ' + up.slice(0, 4).map(t).join('; '), 'Support: ' + dn.slice(0, 4).map(t).join('; ')], reason: d ? `Narx ${d > 0 ? 'support' : 'resistance'} yonida (M15 ATR yarmidan yaqin)` : 'Narx darajalar orasida yoki ikkalasiga ham yaqin', data: { up: up.slice(0, 5), down: dn.slice(0, 5) } };
}
// Every swing high and low of the last 24 bars, not only the latest one (missed levels were found by Claude in the experiment check of 2026-12-29).
// A level counts while no bar before the last two had closed beyond it: closed beyond means broken, not swept. One line per bar and side, the outermost level.
export function sweepsAll(b, sw, back = 12, reach = 24) {
  const out = []; for (let i = Math.max(2, b.n - back); i < b.n; i++) for (const d of [-1, 1]) {
    const S = d < 0 ? sw.sh : sw.sl, ext = d < 0 ? b.h[i] : b.l[i]; let best = null, j = i - 1;
    while (j >= Math.max(1, i - reach)) { const lv = S[j]; let a = j; while (a > 0 && S[a - 1] === lv) a--; if (Number.isFinite(lv) && (lv - ext) * d > 0 && (b.c[i] - lv) * d > 0) { let ok = true; for (let k = a; k < i - 1; k++) if ((b.c[k] - lv) * d < 0) ok = false; if (ok && (best === null || (best - lv) * d > 0)) best = lv; } j = a - 1; }
    if (best !== null) out.push({ dir: d, level: best, t: b.t[i], extreme: ext });
  } return out;
}
function liquidity(s) {
  const v = view(s, 'M15'), b = v.b;
  const q = sweepsAll(b, v.s, 12), lo = q.filter(x => x.dir > 0), hi = q.filter(x => x.dir < 0), d = lo.length && !hi.length ? 1 : hi.length && !lo.length ? -1 : 0;
  return { stance: side(d), summary: q.length ? `3 soatda pastda ${lo.length}, tepada ${hi.length} marta likvidlik olingan.` : '3 soatda likvidlik olinmagan.', evidence: q.length ? q.slice(-4).map(x => `${x.dir > 0 ? 'Pastdagi' : 'Tepadagi'} ${p2(x.level)} teshildi (${p2(x.extreme)}) va qaytdi, ${hm(x.t)} server`) : ["M15 da teshib qaytish yo'q"], reason: d ? 'Faqat bir tomonda likvidlik olingan' : q.length ? 'Ikki tomonda ham olingan, yo\'nalish yo\'q' : "Dalil yo'q", data: { low: lo.length, high: hi.length } };
}
function momentum(s) {
  const o = {}, ev = []; for (const t of ['M5', 'M15', 'H1', 'H4']) { const v = view(s, t), n = v.n; o[t] = { rsi: +rsi(v.b).toFixed(1), move: r2((v.b.c[n] - v.b.c[n - 10]) / v.a[n]) }; ev.push(`${t}: RSI ${o[t].rsi}, 10 sham harakati ${o[t].move} ATR`); }
  const d = o.M15.rsi > 55 && o.H1.rsi > 55 ? 1 : o.M15.rsi < 45 && o.H1.rsi < 45 ? -1 : 0; return { stance: side(d), summary: `RSI M15 ${o.M15.rsi}, H1 ${o.H1.rsi}.`, evidence: ev, reason: d ? `M15 va H1 RSI ikkalasi ${d > 0 ? '55 dan yuqori' : '45 dan past'}` : 'M15 va H1 RSI birga kuchli emas', data: o };
}
function volatility(s) {
  const o = {}, ev = []; for (const t of ['M5', 'M15', 'H1']) { const v = view(s, t); o[t] = r2(v.a[v.n] / med(v.a)); ev.push(`${t}: ATR ${p2(v.a[v.n])} $, odatdagidan ${o[t]}x`); } const bad = o.M5 > 4 || o.M5 < 0.25;
  return { stance: bad ? 'BLOCK' : 'NEUTRAL', summary: `Volatillik odatdagining ${o.M5}x (M5), ${o.H1}x (H1).`, evidence: [...ev, `Spred ${p2(s.ask - s.bid)} $`], reason: bad ? "ATR 0.25–4x chegarasidan tashqarida" : "ATR chegara ichida, yo'nalish bermaydi", data: o };
}
function volume(s) {
  const ev = [], o = {}; for (const t of ['M5', 'M15']) { const v = view(s, t), n = v.n; let a = 0; for (let k = n - 20; k < n; k++) a += v.b.v[k] / 20; o[t] = r2(v.b.v[n] / a); ev.push(`${t}: oxirgi yopilgan shamda ${v.b.v[n]} tik, o'rtachadan ${o[t]}x`); } const m = view(s, 'M5'), dry = m.b.v[m.n] < 0.15 * med(m.b.v);
  return { stance: dry ? 'BLOCK' : 'NEUTRAL', summary: `Tik hajmi o'rtachaning ${o.M5}x (M5), ${o.M15}x (M15).`, evidence: [...ev, 'Haqiqiy hajmni broker bermaydi, bu tiklar soni'], reason: dry ? 'Likvidlik juda past' : o.M15 >= 1.5 ? 'Hajm yuqori, lekin yo\'nalish sifatida sinalmagan' : 'Hajm harakatni tasdiqlamaydi', data: o };
}
const FED = /FOMC|Fed |Nonfarm|CPI|Core PCE|GDP|Powell/i;
function news(s, e) {
  const N = s.news, all = (N?.events || []).filter(x => x.impact === 'HIGH' || FED.test(x.name)), near = all.find(x => Math.abs(x.t - s.time) <= e.cfg.newsMinutes * 60), next = all.find(x => x.t > s.time), fresh = !!N?.ok && s.gmt - N.written < 3600, sec = s.time % 86400, hrs = sec >= HOURS[0] && sec < HOURS[1], why = [];
  if (!fresh) why.push("iqtisodiy taqvim yo'q yoki eskirgan"); if (near) why.push(`${near.name} ${hm(near.t)} server`); if (!s.symbol.in_session) why.push('bozor yopiq'); if (!hrs) why.push(`savdo soatidan tashqari (${hm(s.time)} server, kerak 03:00–21:00)`);
  return { stance: why.length ? 'BLOCK' : 'NEUTRAL', summary: why.length ? `To'siq: ${why.join('; ')}.` : "Yangilik va vaqt bo'yicha to'siq yo'q.", evidence: [`Server vaqti ${hm(s.time)}, bozor ${s.symbol.in_session ? 'ochiq' : 'yopiq'}`, next ? `Keyingi muhim yangilik: ${next.name}, ${new Date(next.t * 1000).toISOString().slice(5, 16).replace('T', ' ')} server` : "Yaqin kunlarda muhim USD yangilik yo'q"], reason: why.length ? why.join('; ') : `±${e.cfg.newsMinutes} daqiqada muhim yangilik yo'q`, data: { next: next || null } };
}
function strategy(s, e) {
  if (!e.tests) throw new Error("strategiya sinovlari fayli yo'q");
  const m5 = view(s, 'M5'), T = m5.b.t[m5.n] + 300, sec = T % 86400, C = [], pass = e.tests.filter(t => t.passed); 
  if (s.time - T < 240 && sec >= HOURS[0] && sec < HOURS[1]) { const c = prepare({ M5: m5.b, M15: fromRows(s.bars.M15), H1: fromRows(s.bars.H1), D1: fromRows(s.bars.D1) }); for (const S of LIST) { const t = e.tests.find(x => x.id === S.id), g = t && S.evaluate(c, c.m5.n - 1, t.params), f = g && finish(c, c.m5.n - 1, g, t.params, { bid: s.bid, ask: s.ask }); if (!f) continue;
    C.push({ id: signalId(S.id, g.key), strategy: S.id, passed: t.passed, trial: !t.passed && (e.trial || []).includes(S.id), dir: f.dir, type: f.type, entry: r2(f.entry), sl: r2(f.sl), tp: r2(f.tp), tps: [1, 2, 3].map(k => r2(f.entry + f.dir * f.dist * f.rr * k / 3)), rr: f.rr, level: r2(f.level), ref: c.m5.c[c.m5.n - 1], T, expiry: T + (f.type === 'limit' ? f.expiry * 60 : 240), why: f.why }); } }
  if (e.held && (e.held.passed || (e.held.trial && (e.trial || []).includes(e.held.strategy))) && !C.some(c => c.id === e.held.id) && s.time < e.held.expiry) C.push(e.held);                     // a tested limit setup stays valid until its own expiry
  const best = C.find(c => c.passed) || C.find(c => c.trial) || null, b = [...e.tests].sort((x, y) => y.gates / y.of - x.gates / x.of)[0];
  return { stance: best ? side(best.dir) : 'BLOCK', summary: `${e.tests.length} strategiyadan ${pass.length} tasi hamma sinovdan o'tgan. Hozir ${C.length} ta setup bor.`, evidence: [...C.map(c => `${c.strategy} ${side(c.dir)} ${p2(c.entry)}, SL ${p2(c.sl)}, TP ${p2(c.tp)}: ${c.passed ? 'sinovdan o\'tgan' : c.trial ? "sinovdan to'liq o'tmagan, DEMO tajriba" : "sinovdan o'tmagan"}`), `Eng yaqini: ${b.id} ${b.gates}/${b.of}, o'tmagani: ${b.failed.join('; ')}`], reason: best ? `${best.strategy}: ${best.why.join(', ')}` : pass.length ? "Sinovdan o'tgan strategiyada setup yo'q" : "Sinovdan to'liq o'tgan strategiya yo'q", data: { candidates: C, best } };
}
// losing trades of this system in a row today, counted from the latest one
export function lossStreak(deals, day, magic) { const cost = new Map(); let n = 0; for (const d of deals || []) { if (d.t < day - 86400 || d.magic !== magic && !cost.has(d.pos)) continue; if (d.entry === 'IN') cost.set(d.pos, d.costs); else if (d.t >= day) n = d.profit + d.costs + (cost.get(d.pos) || 0) < 0 ? n + 1 : 0; } return n; }
function risk(s, e, R) {
  const g = [], add = (name, ok, value, limit) => g.push({ name, ok: !!ok, value, limit }), C = e.cfg, c = R.strategy?.data?.best || null, day = s.time - s.time % 86400, D = (s.deals || []).filter(d => d.t >= day && d.kind !== 'BALANCE'), done = D.reduce((x, d) => x + d.profit + d.costs, 0), pnl = done + s.positions.reduce((x, p) => x + p.profit, 0), lim = -Math.min(C.dailyLossPct / 100 * (s.account.balance - done), C.dailyLossUsd), left = pnl - lim, streak = lossStreak(s.deals, day, C.magic), own = [...s.positions, ...s.orders].filter(p => p.magic === C.magic).length, tot = s.positions.length + s.orders.length;
  add('Hisob DEMO', s.account.mode === 'DEMO', s.account.mode, 'DEMO'); add('MT5 aloqasi', s.connected, s.connected ? 'bor' : 'uzilgan', 'bor'); add('Narx yangi', s.tickAge <= C.tickStaleSec, `${s.tickAge.toFixed(0)} s`, `≤ ${C.tickStaleSec} s`); add('Spred', s.ask - s.bid <= C.maxSpread, `${p2(s.ask - s.bid)} $`, `≤ ${p2(C.maxSpread)} $`);
  add('Kunlik zarar', !!s.deals && pnl > lim, `${p2(pnl)} $`, `> ${p2(lim)} $`); add('Kunlik maqsad', done < C.dailyGoalUsd, `${p2(done)} $`, `< ${p2(C.dailyGoalUsd)} $, keyin to'xtaydi`); add('Ketma-ket zarar', streak < C.maxLossStreak, `${streak} ta`, `< ${C.maxLossStreak} ta`); add('Ochiq savdolar', own < C.maxOwnPositions && tot < C.maxAccountPositions, `${own} ta tizimniki, ${tot} ta jami`, `< ${C.maxOwnPositions} va < ${C.maxAccountPositions}`); add('Kill Switch', !e.killed, e.killed ? 'YOQILGAN' : "o'chiq", "o'chiq");
  let plan = null; if (c) { const m = tradeMath(c, s), l = lotFor(c, s, C, left); plan = { ...l, rr: r2(m.rr), rrNet: r2(m.rrNet) }; add('Stop Loss', c.sl > 0 && m.sidesOk, p2(c.sl), 'majburiy'); add('Risk/Reward', m.rrNet >= C.minNetRR, `1:${p2(m.rrNet)} xarajat bilan`, `≥ ${C.minNetRR}`); add('Lot', l.lots >= s.symbol.vol_min, l.lots ? `${p2(l.lots)} lot, ${p2(l.riskUsd)} $` : `0.01 lot ham ${p2(l.minRiskUsd)} $`, `≤ ${p2(l.limitUsd)} $`); const px = c.dir > 0 ? s.ask : s.bid, run = c.type === 'limit' ? (px - c.entry) * c.dir : (px - c.ref) * c.dir; add('Narx qochmagan', c.type === 'limit' ? run > 0 : run < 0.25 * m.dist && run > -0.5 * m.dist, `${p2(run)} $`, c.type === 'limit' ? '> 0, limit narxiga hali yetmagan' : `< ${p2(0.25 * m.dist)} $`); add('Takroriy signal', !e.used?.has(c.id), e.used?.has(c.id) ? 'ishlatilgan' : 'yangi', 'yangi'); }
  const bad = g.filter(x => !x.ok); return { stance: bad.length ? 'BLOCK' : 'NEUTRAL', summary: bad.length ? `Ruxsat yo'q: ${bad.map(x => x.name).join(', ')}.` : c ? `Ruxsat: ${p2(plan.lots)} lot, xavf ${p2(plan.riskUsd)} $.` : 'Umumiy risk shartlari bajarilgan, tekshiradigan signal yo\'q.', evidence: g.map(x => `${x.ok ? '✓' : '✗'} ${x.name}: ${x.value} (chegara ${x.limit})`), reason: bad.length ? bad.map(x => `${x.name}: ${x.value}`).join('; ') : 'Hamma risk shartlari bajarilgan', data: { gates: g, plan, signal: c?.id || null, approved: !bad.length && !!c, dayPnl: r2(pnl), dayDone: r2(done), dayLimit: r2(lim), left: r2(left), streak } };
}
function reviewer(s, e, R) {
  const f = [], q = integrity(s), other = Object.values(R), c = R.strategy?.data?.best; f.push(...q.faults); const alien = other.filter(r => r.snapshot !== s.id); if (alien.length) f.push(`${alien.length} agent boshqa vaqtdagi ma'lumotni ishlatgan`); const down = AGENTS.filter(([id]) => id !== 'reviewer' && R[id]?.status !== 'ONLINE'); if (down.length) f.push('Ishlamayotgan agent: ' + down.map(x => x[1]).join(', '));
  const a = atrRaw(s.bars.M15.slice(0, -1)), b = view(s, 'M15'); if (Math.abs(a - b.a[b.n]) > 0.01) f.push('M15 ATR ikki usulda har xil chiqdi');
  if (c) { const raw = [...s.bars.M5, ...s.bars.M15, ...s.bars.D1.slice(-12)], m = tradeMath(c, s); if (!m.sidesOk) f.push("SL yoki TP noto'g'ri tomonda"); if (!s.bars.M5.some(r => r[0] === c.T - 300) || s.bars.M5.at(-1)[0] < c.T) f.push('signal shami yopilmagan'); if (!raw.some(r => Math.abs(r[2] - c.level) < 0.011 || Math.abs(r[3] - c.level) < 0.011)) f.push('signal darajasi shamlarda topilmadi'); if (Math.abs(m.rr - c.rr) > 0.05) f.push('R/R mos emas'); }
  return { stance: f.length ? 'BLOCK' : 'NEUTRAL', summary: f.length ? `Xato: ${f.join('; ')}.` : `Ma'lumot toza: ${q.compared} ta M5 shami M1 bilan mos.`, evidence: [`M1→M5: ${q.compared - q.mismatches}/${q.compared} mos`, `M15 ATR: ${p2(b.a[b.n])} va ${p2(a)} (ikkinchi usul)`, `${other.length - alien.length}/${other.length} agent bir xil snapshot ishlatgan`], reason: f.length ? f.join('; ') : c ? 'Signal hisoblari mustaqil tasdiqlandi' : "Tasdiqlaydigan signal yo'q, ma'lumotda xato topilmadi", data: { faults: f } };
}
const RUN = { scanner, trend, structure: market, levels: supports, liquidity, momentum, volatility, volume, news, strategy, risk, reviewer };
// env: { cfg, tests, killed, used:Set, inject }. A failing agent never stops the others; its report is ERROR and that alone means NO TRADE.
export function runAgents(s, env) {
  const R = {}; for (const [id, name] of AGENTS) { const t0 = performance.now(); let r; try { if (!s.ok) throw new Error(s.why); if (env.inject === id) throw new Error('sinov xatosi'); r = { status: 'ONLINE', ...RUN[id](s, env, R) }; } catch (x) { r = { status: s.ok ? 'ERROR' : 'OFFLINE', stance: 'BLOCK', summary: x.message, evidence: [], reason: 'Agent javob bermadi', data: null }; } R[id] = { id, name, snapshot: s.id || null, time: s.time || null, ms: +(performance.now() - t0).toFixed(1), ...r }; }
  return R;
}
export function combine(R, s) {
  const L = Object.values(R), D = DIRECTIONAL.map(k => R[k]).filter(r => r?.status === 'ONLINE'), by = k => D.filter(r => r.stance === k).map(r => r.name), buy = by('BUY'), sell = by('SELL');
  return { online: L.filter(r => r.status === 'ONLINE').length, of: AGENTS.length, sameSnapshot: L.length === AGENTS.length && L.every(r => r.snapshot === s.id && !!s.id), buy, sell, neutral: by('NEUTRAL'), blocks: L.filter(r => r.stance === 'BLOCK').map(r => ({ agent: r.name, reason: r.status === 'ONLINE' ? r.reason : r.summary })), conflict: buy.length > 0 && sell.length > 0 ? `${buy.join(', ')} yuqoriga, ${sell.join(', ')} pastga` : null };
}
