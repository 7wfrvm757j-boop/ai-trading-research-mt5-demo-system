// Live fault test: stops the terminal's own server process and waits for the supervisor to bring it back.
import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
const f = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'data', 'supervisor.log'), u = 'http://127.0.0.1:8787', st = async () => (await fetch(u + '/api/state', { signal: AbortSignal.timeout(2000) })).json(), sleep = ms => new Promise(r => setTimeout(r, ms));
const pid = () => +[...fs.readFileSync(f, 'utf8').matchAll(/server started pid (\d+)/g)].at(-1)[1], a = pid(), t0 = Date.now(); console.log('before: up', (await st()).up, 's'); process.kill(a);
let j = null; while (!j && Date.now() - t0 < 30000) { await sleep(250); try { const x = await st(); if (pid() !== a && x.cycles > 0) j = x; } catch { } }
console.log(j ? `PASS  back after ${((Date.now() - t0) / 1000).toFixed(1)} s, agents online ${j.agents.filter(x => x.status === 'ONLINE').length}/12, simulated balance kept ${j.paper.balance}` : 'FAIL  did not come back'); process.exit(j ? 0 : 1);
