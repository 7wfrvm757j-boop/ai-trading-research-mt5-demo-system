// Which strategies are allowed to trade. A strategy passes only when every gate of the research AND of the separate study is true.
import fs from 'node:fs'; import path from 'node:path';
const load = f => { try { return JSON.parse(fs.readFileSync(f, 'utf8')); } catch { return null; } };
export function loadTests(dir) {
  const R = load(path.join(dir, 'research.json')), T = load(path.join(dir, 'strategy_tests.json')), P = load(path.join(dir, 'replay.json')), M = load(path.join(dir, 'momentum_tests.json')); if (!R) return null;
  return [...R.strategies, ...(M?.strategies || [])].map(q => {
    const s = [...(T?.strategies || []), ...(M?.strategies || [])].find(x => x.id === q.id), gate = { ...q.gate, ...(s ? s.gate : { 'Double cost: all data > 0 and OOS > 0': null }) }, rt = P?.[q.id] || null, v = Object.values(gate);
    return { id: q.id, name: q.name, params: q.params, gates: v.filter(Boolean).length, of: v.length, failed: Object.entries(gate).filter(x => !x[1]).map(x => x[0] + (x[1] === null ? " (o'tkazilmagan)" : '')), realTicks: rt, passed: v.every(Boolean) && !!rt && rt.mt5Usd > 0, TRAIN: q.TRAIN, VALID: q.VALID, OOS: q.OOS, WF: q.walkForward, double: s ? { ALL: s.cost.x2.ALL, OOS: s.cost.x2.OOS } : null, stability: q.stability };
  });
}
