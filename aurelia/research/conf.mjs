// Signal confidence from the twelve agents' votes. RESEARCH ONLY: not imported by the live system. Fixed on 2026-12-29 before the first result was seen.
//
// Formula A, plain share: votes for the direction / (votes for + votes against) of the six direction agents. NEUTRAL is not counted. At least mv votes must be given.
//    With six voters only 4/5 = 80%, 5/6 = 83% and 100% exist above 80%, so the group 90-94% is empty by arithmetic.
// Formula B, twelve-agent score: (six direction agents + Strategy Analyst: for 1, neutral 0.5, against 0; the five checkers Volatility, Volume, News, Risk, Reviewer: pass 1) / 12.
//    News has no history and Risk is applied later, so both count as passed here. Any BLOCK of Volatility or Volume means no signal in A and in B.
// Direction = the side with more votes; equal = no signal. Groups: 80-89 = [80, 90), 90-94 = [90, 95), 95-100 = [95, 100].
// One signal per episode: a side gives a new signal only when it has been under the threshold for `cool` minutes. A second bar of the same episode is not a signal.
// Trade: market entry at the next tick, stop sl x ATR(M15), target rr times the stop. Spread at most 0.50 $, server hours 03:00-21:00. 12 sets per formula, chosen on TRAIN.
import fs from 'node:fs'; import { HOURS } from '../lib/strategies.mjs';
const cart = g => Object.entries(g).reduce((a, [k, v]) => a.flatMap(x => v.map(y => ({ ...x, [k]: y }))), [{}]);
export const GROUPS = { '80': [80, 101], '80_89': [80, 90], '90_94': [90, 95], '95_100': [95, 101] };
export const GRID = { A: cart({ mv: [3, 4], sl: [1, 2], rr: [1, 2, 3], cool: [60] }), B: cart({ mv: [0], sl: [1, 2], rr: [1, 2, 3], cool: [60, 180] }) };
export function loadVotes(files) { const V = new Map(); for (const f of files) for (const l of fs.readFileSync(f, 'utf8').split('\n')) { if (!l) continue; const v = l.split(',').map(Number); V.set(v[0], v.slice(1)); } return V; }
// one bar: direction and both percentages
export function score(v, strat) {
  let f = 0, a = 0; for (let k = 0; k < 6; k++) if (v[k] > 0) f++; else if (v[k] < 0) a++; const d = Math.sign(f - a); if (!d || v[6] === 9 || v[7] === 9) return null; const yes = Math.max(f, a), no = Math.min(f, a), st = strat ? (strat === d ? 1 : 0) : 0.5;
  return { d, yes, no, n: yes + no, A: 100 * yes / (yes + no), B: 100 * (yes + 0.5 * (6 - yes - no) + st + 5) / 12 };
}
export function table(ctx, votes, strat) { const S = new Array(ctx.m5.n).fill(null); for (let i = 0; i < ctx.m5.n; i++) { const v = votes.get(ctx.m5.t[i] + 300); if (v) S[i] = score(v, strat[i]); } return S; }
// first bars of episodes inside [lo, hi)
export function starts(ctx, S, F, [lo, hi], mv, cool) { const out = new Int8Array(ctx.m5.n), last = { 1: -1e12, '-1': -1e12 }; let raw = 0; for (let i = 0; i < ctx.m5.n; i++) { const s = S[i]; if (!s || s.n < mv || s[F] < lo - 1e-9 || s[F] >= hi - 1e-9) continue; raw++; const T = ctx.m5.t[i]; if (T - last[s.d] > cool * 60) out[i] = s.d; last[s.d] = T; } out.raw = raw; return out; }
export function strategies(ctx, S, m1, map) {
  const L = {}; for (const F of ['A', 'B']) for (const [g, r] of Object.entries(GROUPS)) { const memo = {}, id = `CONF${F}_${g}`; L[id] = { id, name: `Confidence ${F} ${g}`, grid: GRID[F], evaluate(c, i, p) { const E = memo[p.mv + '|' + p.cool] ||= starts(ctx, S, F, r, p.mv, p.cool), d = E[i]; return d && m1.sp[map[i]] <= 0.5 && c.i15[i] >= 30 ? { dir: d, type: 'market', sl: c.m5.c[i] - d * p.sl * c.a15[c.i15[i]], key: 'C' + d + c.m5.t[i], level: c.m5.c[i], why: [] } : null; } }; } return L;
}
// what the Strategy Analyst would show at bar i: the side of the setups of all strategies, 0 when there is none or both sides
export function stratSide(ctx, list) { const out = new Int8Array(ctx.m5.n); for (let i = 300; i < ctx.m5.n; i++) { const s = (ctx.m5.t[i] + 300) % 86400; if (s < HOURS[0] || s >= HOURS[1]) continue; let b = 0, q = 0; for (const [S, p] of list) { const g = S.evaluate(ctx, i, p); if (g) g.dir > 0 ? b++ : q++; } out[i] = b && !q ? 1 : q && !b ? -1 : 0; } return out; }
// result of one trade opened at minute k, same fills as lib/sim.mjs (market entry), independent of any other trade. Returns R.
export function outcome(m1, k, d, dist, rr, slip = 0.05, com = 0.06) {
  const e = (d > 0 ? m1.o[k] + m1.sp[k] : m1.o[k]) + d * slip, ref = e - d * slip, S = ref - d * dist, P = ref + d * rr * dist, lim = Math.min(m1.t[k] + 28800, m1.t[k] - m1.t[k] % 86400 + 81900);
  for (let x = k; x < m1.n; x++) { const o = d > 0 ? m1.o[x] : m1.o[x] + m1.sp[x]; if (m1.t[x] >= lim) return ((o - e) * d - com) / dist; if (d > 0 ? m1.l[x] <= S : m1.ah[x] >= S) return (((d > 0 ? Math.min(S, o) : Math.max(S, o)) - e) * d - slip - com) / dist; if (d > 0 ? m1.h[x] >= P : m1.al[x] <= P) return ((P - e) * d - com) / dist; } return NaN;
}
// logistic regression by Newton steps with a small ridge
export function logit(X, y, ridge = 1) { const m = X[0].length; let w = new Array(m).fill(0); for (let it = 0; it < 25; it++) { const g = w.map(v => -ridge * v), H = Array.from({ length: m }, (_, a) => w.map((_, b) => a === b ? ridge : 0)); X.forEach((x, i) => { const p = 1 / (1 + Math.exp(-x.reduce((s, v, k) => s + v * w[k], 0))), q = p * (1 - p); for (let a = 0; a < m; a++) { g[a] += (y[i] - p) * x[a]; for (let b = 0; b < m; b++) H[a][b] += q * x[a] * x[b]; } }); for (let a = 0; a < m; a++) { const z = H[a][a]; for (let b = a; b < m; b++) H[a][b] /= z; g[a] /= z; for (let r = 0; r < m; r++) if (r !== a) { const f = H[r][a]; if (f) { for (let b = a; b < m; b++) H[r][b] -= f * H[a][b]; g[r] -= f * g[a]; } } } w = w.map((v, a) => v + g[a]); if (Math.max(...g.map(Math.abs)) < 1e-8) break; } return w; }
export const prob = (w, x) => 1 / (1 + Math.exp(-x.reduce((s, v, k) => s + v * w[k], 0)));
