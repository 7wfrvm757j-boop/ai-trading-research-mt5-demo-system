// DEMO EXPERIMENT permission. Off unless data/experiment.json exists, is written by experiment.mjs with the owner's permission, and has not expired.
// It only lets a listed strategy that failed a test become a signal. Agents, Claude, Risk Manager, gate, limits, Kill Switch and the robot's own checks all stay.
// The robot has its own second lock: InpAllowed.
import fs from 'node:fs'; import path from 'node:path';
// MOMENTUM failed five of its eight tests, so it is a separate exception with its own word of permission
// 2026-12-29 evening: the owner removed RETEST and VOLBRK and asked for liquidity sweeps ("bank manipulyatsiyasi") instead. SWEEP passed 4 of 8 tests.
export const TRIAL = ['SWEEP'], EXTRA = ['MOMENTUM'], FILE = 'experiment.json', DAYS = 2;       // the owner allowed 1-2 days on 2026-12-29; day limits count per day as before
export function experiment(dir, s) {
  const no = why => ({ on: false, strategies: [], why }); let j; try { j = JSON.parse(fs.readFileSync(path.join(dir, FILE), 'utf8')); } catch { return no('yoqilmagan'); }
  if (j?.on !== true || !Array.isArray(j.strategies) || !j.strategies.length || j.strategies.some(x => ![...TRIAL, ...EXTRA].includes(x)) || !(Number.isFinite(j.from) && Number.isFinite(j.until) && j.until > j.from && j.until - j.from <= DAYS * 86400)) return no("ruxsat fayli noto'g'ri");
  if (!s?.ok) return no("jonli ma'lumot yo'q"); if (s.account.mode !== 'DEMO') return no('hisob DEMO emas'); if (s.time < j.from || s.time >= j.until) return no('ruxsat muddati tugagan');
  return { on: true, strategies: j.strategies, until: j.until, why: null };
}
