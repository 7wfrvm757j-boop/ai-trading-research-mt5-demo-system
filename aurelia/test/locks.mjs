// Checks lock 1 against a COPY of the live MT5 data in a temporary folder: node test/locks.mjs
// The live experiment file, the live robot folder and MT5 are not touched, so nothing can be traded by this check.
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import { spawnSync } from 'node:child_process'; import { fileURLToPath } from 'node:url';
import { System } from '../lib/system.mjs';
const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..'), live = process.env.AURELIA_DIR || path.join(process.env.APPDATA, 'MetaQuotes', 'Terminal', 'Common', 'Files', 'AURELIA'), cfg = JSON.parse(fs.readFileSync(path.join(ROOT, 'config.json'), 'utf8')); let ok = 0, n = 0;
const say = (name, good, got) => { n++; if (good) ok++; console.log(`${good ? 'PASS' : 'FAIL'}  ${name}: ${got}`); };
const files = ['live.json', 'news.json', 'deals.json', ...['M1', 'M5', 'M15', 'M30', 'H1', 'H4', 'D1'].map(t => `bars_${t}.json`)];
function run(mode, args) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'lock-')), data = path.join(dir, 'data'); fs.mkdirSync(data); fs.mkdirSync(path.join(dir, 'bot')); for (const f of files) fs.copyFileSync(path.join(live, f), path.join(dir, f)); for (const f of ['research.json', 'strategy_tests.json', 'momentum_tests.json', 'replay.json']) if (fs.existsSync(path.join(ROOT, 'data', f))) fs.copyFileSync(path.join(ROOT, 'data', f), path.join(data, f));
  const f = path.join(dir, 'live.json'), L = JSON.parse(fs.readFileSync(f, 'utf8')); if (mode) L.account.mode = mode; fs.writeFileSync(f, JSON.stringify(L));
  const p = spawnSync(process.execPath, [path.join(ROOT, 'experiment.mjs'), ...args], { env: { ...process.env, AURELIA_DIR: dir, AURELIA_DATA: data }, encoding: 'utf8' }), sys = new System({ bridgeDir: dir, dataDir: data, cfg, ask: async () => { throw new Error('sinov: Claude chaqirilmaydi'); } }); const q = sys.pass(); const r = { code: p.status, out: p.stdout.trim().split('\n')[0], trial: sys.trial, mode: q.s.account?.mode, ok: q.s.ok, why: q.s.why, tests: sys.tests, cmd: fs.existsSync(path.join(dir, 'bot', 'command.txt')) }; fs.rmSync(dir, { recursive: true, force: true }); return r;
}
const YES = '--egasi-ruxsat-berdi', was = fs.existsSync(path.join(ROOT, 'data', 'experiment.json')); let r;
r = run(null, ['on']); say('without the permission word it stays closed', r.code === 1 && !r.trial.on, r.out);
r = run(null, ['on', YES]); say('variant A on the live DEMO account opens SWEEP only', r.code === 0 && r.mode === 'DEMO' && r.trial.on && String(r.trial.strategies) === 'SWEEP', `${r.out}; ${r.trial.strategies}, hisob ${r.mode}`); say('no strategy is called passed', r.tests.every(t => !t.passed), `${r.tests.filter(t => t.passed).length} / ${r.tests.length}`); say('it ends at 21:00 server, 00:00 Tashkent', r.trial.until % 86400 === 75600, new Date((r.trial.until + 10800) * 1000).toISOString().slice(0, 16));
r = run(null, ['on', YES, '--kun=2']); say('two days, as the owner allowed', r.code === 0 && r.trial.on && String(r.trial.strategies) === 'SWEEP', new Date((r.trial.until + 10800) * 1000).toISOString().slice(0, 16)); r = run(null, ['on', YES, '--kun=3']); say('three days: refused', r.code === 1 && !r.trial.on, r.out);
for (const m of ['REAL', 'CONTEST']) { r = run(m, ['on', YES]); say(`${m} account: refused`, r.code === 1 && !r.trial.on && !r.cmd, r.out); }
say('the live lock was not changed by this check', fs.existsSync(path.join(ROOT, 'data', 'experiment.json')) === was, was ? 'OCHIQ' : 'YOPIQ'); console.log(`${ok}/${n} passed`); process.exit(ok === n ? 0 : 1);
