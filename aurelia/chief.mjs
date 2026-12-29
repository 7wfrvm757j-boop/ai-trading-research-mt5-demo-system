// Claude's side of the desk.   node chief.mjs case [file]     freezes the present market into a case and prints it
//                               node chief.mjs decide <file>   hands in Claude's written decision (JSON) for that case
import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
const HERE = path.dirname(fileURLToPath(import.meta.url)), PORT = +(process.env.PORT || JSON.parse(fs.readFileSync(path.join(HERE, 'config.json'), 'utf8')).port), [, , cmd, file] = process.argv;
const post = (p, body) => fetch(`http://127.0.0.1:${PORT}${p}`, { method: 'POST', headers: { 'x-aurelia': '1' }, body, signal: AbortSignal.timeout(10000) }).then(async r => [r.status, await r.json()]);
if (cmd === 'case') { const [c, k] = await post('/api/case'); if (c !== 200) { console.error('Holat ochilmadi:', k.error); process.exit(1); } const t = JSON.stringify(k); if (file) fs.writeFileSync(file, t); console.log(t); }
else if (cmd === 'decide' && file) { const [c, r] = await post('/api/decide', fs.readFileSync(file, 'utf8')); console.log(c === 200 ? 'Qabul qilindi' : 'RAD: ' + r.errors.join('; ')); process.exit(c === 200 ? 0 : 1); }
else { console.error('node chief.mjs case [file] | decide <file>'); process.exit(2); }
