// What the live agents would have said at every closed M5 bar of the past. RESEARCH ONLY, reads the live agent code and never changes it.
//   node research/votes.mjs <price dir> <out csv> <part> <parts>      one part of the years, so that parts can run side by side
//   node research/votes.mjs <price dir> check <moments>               compares with the full live path (bridge files -> snapshot -> twelve agents) at random moments
// The agent functions are taken from lib/agents.mjs as they are. Only the bar window is served from memory. News has no history here, so it is not voted on.
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import { fileURLToPath, pathToFileURL } from 'node:url';
import { loadM1 } from '../lib/data.mjs'; import { TF, aggregate, slice, atr, ema, structure } from '../lib/ta.mjs'; import { AGENTS, runAgents } from '../lib/agents.mjs'; import { Reader, takeSnapshot } from '../lib/snapshot.mjs'; import { HOURS } from '../lib/strategies.mjs';
export const SIX = ['scanner', 'trend', 'structure', 'levels', 'liquidity', 'momentum'];
const LIB = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'lib'), num = { BUY: 1, SELL: -1, NEUTRAL: 0, BLOCK: 9 };
export async function openAgents() {                          // the same source text with its helpers exported and `view` replaced by a cached one
  let s = fs.readFileSync(path.join(LIB, 'agents.mjs'), 'utf8').replace(/from '\.\//g, `from '${pathToFileURL(LIB).href}/`); const a = 'function view(s, t) {'; if (s.split(a).length !== 2) throw new Error('agents.mjs changed'); s = s.replace(a, 'function view(s, t) { return s.view(t); } function oldView(s, t) {') + '\nexport { trend, market, supports, liquidity, momentum, volatility, volume };\n';
  const f = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'votes-')), 'agents_open.mjs'); fs.writeFileSync(f, s); const m = await import(pathToFileURL(f).href); fs.rmSync(path.dirname(f), { recursive: true, force: true }); return m;
}
export function voter(A, m1, vol = null) {
  const B = Object.fromEntries(['M5', 'M15', 'H1', 'H4', 'D1'].map(t => [t, aggregate(m1, TF[t])])), at = Object.fromEntries(Object.keys(B).map(t => [t, 0])), keep = {};
  if (vol) for (const t of ['M5', 'M15']) { const b = B[t]; for (let i = 0; i < b.n; i++) { let v = 0; for (let k = 0; k < TF[t]; k += 300) v += vol.get(b.t[i] + k) ?? 0; b.v[i] = v; } }
  return k => {                                                // k: index of the forming minute, times must grow
    const T = m1.t[k], bid = m1.o[k]; for (const t in B) { const b = B[t]; while (at[t] + 1 < b.n && b.t[at[t] + 1] <= T) at[t]++; }
    const view = t => { const j = at[t]; if (keep[t]?.j === j) return keep[t].v; const b = slice(B[t], Math.max(0, j - 699), j), v = { b, n: b.n - 1, a: atr(b), s: structure(b), e20: ema(b, 20), e50: ema(b, 50) }; keep[t] = { j, v }; return v; }, s = { bid, ask: bid + m1.sp[k], view };
    const D = view('D1'), mv = bid - B.D1.o[at.D1], scan = Math.abs(mv) >= 0.4 * D.a[D.n] ? Math.sign(mv) : 0, vo = A.volatility(s), vm = A.volume(s);
    return [scan, num[A.trend(s).stance], num[A.market(s).stance], num[A.supports(s).stance], num[A.liquidity(s).stance], num[A.momentum(s).stance], vo.stance === 'BLOCK' ? 9 : 0, vm.stance === 'BLOCK' ? 9 : 0, vo.data.M5, vm.data.M5];
  };
}
export function readVol(dir) { return new Map(fs.readFileSync(path.join(dir, 'm5_vol.csv'), 'latin1').split('\n').map(l => l.split(',').map(Number)).filter(v => v.length === 6).map(v => [v[0], v[5]])); }
if (import.meta.url === pathToFileURL(process.argv[1] || '').href) {
  const [, , dir, out, a, b] = process.argv, m1 = loadM1([path.join(dir, 'm1_hist.csv'), path.join(dir, 'm1_real.csv')]), A = await openAgents(), m5 = aggregate(m1, 300), ks = []; { let k = 0; for (let i = 300; i < m5.n; i++) { const T = m5.t[i] + 300, s = T % 86400; while (k < m1.n && m1.t[k] < T) k++; if (k < m1.n && m1.t[k] - T <= 600 && s >= HOURS[0] && s < HOURS[1] && T - m1.t[0] > 60 * 86400) ks.push([T, k]); } }
  if (out === 'check') {
    const { writeBridge } = await import('../test/fake.mjs'), cfg = JSON.parse(fs.readFileSync(path.join(LIB, '..', 'config.json'), 'utf8')), d = fs.mkdtempSync(path.join(os.tmpdir(), 'chk-')), V = voter(A, m1), n = +a, pick = []; let seed = 5; for (let i = 0; i < n; i++) { seed = (seed * 1664525 + 1013904223) >>> 0; pick.push(ks[Math.floor((i + seed / 4294967296) * ks.length / n)]); } let same = 0, all = 0; const diff = {};
    for (const [, k] of pick) { const lo = Math.max(0, k - 1100000), sub = lo ? { ...slice(m1, lo, m1.n), sp: m1.sp.subarray(lo) } : m1; writeBridge(d, sub, k - lo, { sec: 2, spread: 0.2 }); const s = takeSnapshot(new Reader(d)), R = runAgents(s, { cfg, tests: null, trial: [], killed: false, used: new Set(), held: null }), q = V(k), w = [...SIX, 'volatility', 'volume']; w.forEach((id, i) => { all++; const r = num[R[id].stance]; if (r === q[i]) same++; else diff[id] = (diff[id] || 0) + 1; }); }
    fs.rmSync(d, { recursive: true, force: true }); console.log(`moments ${pick.length}, votes equal ${same}/${all}`, diff);
  } else {
    const vol = readVol(dir), V = voter(A, m1, vol), p = +a, P = +b, q = ks.slice(Math.floor(ks.length * p / P), Math.floor(ks.length * (p + 1) / P)), L = []; for (const [T, k] of q) L.push([T, ...V(k)].join()); fs.writeFileSync(out, L.join('\n') + '\n'); console.log(`part ${p + 1}/${P}: ${L.length} bars`);
  }
}
