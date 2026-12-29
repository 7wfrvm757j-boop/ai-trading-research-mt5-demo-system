// How well each agent worked, measured only from data/log/*.jsonl (written live) and never from a simulation.
// A direction is right when the real price 60 minutes later is on that side. Neighbouring checks overlap, so the number of separate hours is given too.
import fs from 'node:fs'; import path from 'node:path'; import { AGENTS, DIRECTIONAL } from './agents.mjs';
export function readLog(dir, from, to = Infinity) {
  let f = []; try { f = fs.readdirSync(path.join(dir, 'log')).filter(x => x.endsWith('.jsonl')).sort(); } catch { return []; } const out = [];
  for (const x of f) for (const l of fs.readFileSync(path.join(dir, 'log', x), 'utf8').split('\n')) { if (!l) continue; let j; try { j = JSON.parse(l); } catch { continue; } j.t = Math.floor(Date.parse(j.at) / 1000) + 7200; if (j.t >= from && j.t < to) out.push(j); }      // server time = UTC+2
  return out;
}
const read = a => typeof a === 'string' ? { status: a.split(' ')[0], stance: a.split(' ')[1] } : a || { status: 'MISSING' };
export function score(log, ahead = 3600, slack = 600) {
  const D = log.filter(x => x.kind === 'decision' && x.agents && x.snapshot && x.bid > 0);
  const later = D.map((x, i) => { let j = i + 1; while (j < D.length && D[j].t < x.t + ahead) j++; return j < D.length && D[j].t <= x.t + ahead + slack ? D[j].bid : null; });
  return AGENTS.map(([id, name]) => {
    const r = { id, name, checks: D.length, online: 0, faults: 0, blocks: 0, buy: 0, sell: 0, neutral: 0, changes: 0, ms: 0, judged: 0, right: 0, hours: 0, rate: null, directional: DIRECTIONAL.includes(id) }, H = new Set(); let was = null, ms = 0;
    D.forEach((x, i) => { const a = read(x.agents[id]); if (a.status !== 'ONLINE') { r.faults++; return; } r.online++; if (a.ms) { r.ms += a.ms; ms++; } if (was !== null && was !== a.stance) r.changes++; was = a.stance; if (a.stance === 'BLOCK') r.blocks++; else r[a.stance.toLowerCase()]++;
      const d = a.stance === 'BUY' ? 1 : a.stance === 'SELL' ? -1 : 0; if (!r.directional || !d || later[i] === null || later[i] === x.bid) return; r.judged++; H.add(Math.floor(x.t / 3600)); if ((later[i] - x.bid) * d > 0) r.right++; });
    r.ms = ms ? +(r.ms / ms).toFixed(1) : null; r.hours = H.size; r.rate = r.judged ? +(100 * r.right / r.judged).toFixed(0) : null; return r;
  });
}
