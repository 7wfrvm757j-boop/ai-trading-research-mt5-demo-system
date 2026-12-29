// Loading of the MT5 tester export and the fixed split. Same code as terminal/research/run.mjs.
import fs from 'node:fs';
import { TF, aggregate, makeBars } from './ta.mjs'; import { prepare } from './strategies.mjs';
const U = (y, m, d = 1) => Date.UTC(y, m - 1, d) / 1000;
export const SPLIT = { TRAIN: [U(2023, 6), U(2025, 3)], VALID: [U(2025, 3), U(2025, 12)], OOS: [U(2025, 12), U(2027, 1)] };

export function loadM1(files) {
  const rows = []; for (const f of files) { if (!fs.existsSync(f)) continue; const s = fs.readFileSync(f, 'latin1'); let a = 0; while (a < s.length) { let b = s.indexOf('\n', a); if (b < 0) b = s.length; if (b - a > 20) rows.push(s.slice(a, b)); a = b + 1; } }
  const m = makeBars(rows.length); m.ah = new Float64Array(rows.length); m.al = new Float64Array(rows.length); let n = 0, last = 0; m.wide = 0; m.wideDay = 0;
  for (const r of rows) { const v = r.split(',').map(Number); if (!(v[0] > last)) continue; if (v[8] > 5) { m.wide++; if (v[7] > 3 || v[0] % 86400 < 7200) m.wideDay++; else continue; } last = v[0]; m.t[n] = v[0]; m.o[n] = v[1]; m.h[n] = v[2]; m.l[n] = v[3]; m.c[n] = v[4]; m.ah[n] = v[5]; m.al[n] = v[6]; m.v[n] = v[7]; m.sp[n] = v[8]; n++; }
  m.n = n; for (const k of ['t', 'o', 'h', 'l', 'c', 'v', 'sp', 'ah', 'al']) m[k] = m[k].subarray(0, n); return m;
}
export function context(m1) {
  const tf = {}; for (const k of ['M5', 'M15', 'H1', 'D1']) tf[k] = aggregate(m1, TF[k]);
  const ctx = prepare(tf), map = new Int32Array(ctx.m5.n); let k = 0;
  for (let i = 0; i < ctx.m5.n; i++) { while (k < m1.n && m1.t[k] < ctx.m5.t[i] + 300) k++; map[i] = k; }
  return { ctx, map };
}
