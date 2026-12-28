// When does the broker's gold session really end, and how wide is the spread by hour?
import path from 'node:path'; import { loadM1 } from './run.mjs';
const m = loadM1([path.join(process.argv[2], 'm1_hist.csv'), path.join(process.argv[2], 'm1_real.csv')]), day = new Map(), hr = Array.from({ length: 24 }, () => []);
for (let i = 0; i < m.n; i++) { const d = Math.floor(m.t[i] / 86400); day.set(d, m.t[i] % 86400); if (m.t[i] > Date.UTC(2025, 11, 1) / 1000) hr[Math.floor(m.t[i] % 86400 / 3600)].push(m.sp[i]); }
const mon = {}; for (const [d, s] of day) { const k = new Date(d * 864e5), key = k.toISOString().slice(0, 7); if (k.getUTCDay() === 0 || k.getUTCDay() === 6) continue; const h = `${String(Math.floor(s / 3600)).padStart(2, '0')}:${String(Math.floor(s % 3600 / 60)).padStart(2, '0')}`; (mon[key] ||= {})[h] = (mon[key][h] || 0) + 1; }
for (const k in mon) console.log(k, Object.entries(mon[k]).sort((a, b) => b[1] - a[1]).slice(0, 4).map(x => x.join(' x')).join(', '));
hr.forEach((a, h) => { if (a.length) { a.sort((x, y) => x - y); console.log(`hour ${h}: median spread ${a[a.length >> 1].toFixed(2)} p99 ${a[Math.floor(a.length * 0.99)].toFixed(2)} max ${a[a.length - 1].toFixed(2)}`); } });
// where is the New York open? ticks in the five minutes after 15:30 and 16:30 server time
const ny = {}; for (let i = 0; i < m.n; i++) { if (m.t[i] < Date.UTC(2025, 11, 1) / 1000) continue; const s = m.t[i] % 86400, w = s >= 55800 && s < 56100 ? 0 : s >= 59400 && s < 59700 ? 1 : -1; if (w < 0) continue; const k = new Date(m.t[i] * 1000).toISOString().slice(0, 7); (ny[k] ||= [0, 0])[w] += m.v[i]; }
console.log('ticks after 15:30 / 16:30 server: ' + Object.entries(ny).map(([k, v]) => `${k} ${(v[0] / 1000).toFixed(0)}k/${(v[1] / 1000).toFixed(0)}k`).join(', '));
