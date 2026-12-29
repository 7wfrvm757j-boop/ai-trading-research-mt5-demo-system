// Second arithmetic, written separately from ta.mjs and working on the raw MT5 rows [t,o,h,l,c,v,spread]. Used by the reviewer and by Claude's case.
export const SEC = { M1: 60, M5: 300, M15: 900, M30: 1800, H1: 3600, H4: 14400, D1: 86400 };
export function emaRaw(rows, len) { let e = rows[0][4]; const a = 2 / (len + 1); for (let i = 1; i < rows.length; i++) e = e * (1 - a) + rows[i][4] * a; return e; }
export function atrRaw(rows, len = 14) { let s = 0; for (let i = rows.length - len; i < rows.length; i++) s += Math.max(rows[i][2] - rows[i][3], Math.abs(rows[i][2] - rows[i - 1][4]), Math.abs(rows[i][3] - rows[i - 1][4])); return s / len; }
export function rsiRaw(rows, len = 14) { let up = 0, dn = 0; for (let i = 1; i <= len; i++) { const d = rows[i][4] - rows[i - 1][4]; d > 0 ? up += d : dn -= d; } up /= len; dn /= len; for (let i = len + 1; i < rows.length; i++) { const d = rows[i][4] - rows[i - 1][4]; up += (Math.max(d, 0) - up) / len; dn += (Math.max(-d, 0) - dn) / len; } return dn === 0 ? 100 : 100 * up / (up + dn); }
// bars are ordered, high/low are consistent, M5 equals its five M1 bars, and the quote lies near the last minute
export function integrity(snap) {
  const f = [], B = snap.bars; let cmp = 0, bad = 0;
  for (const t in B) for (let i = 0; i < B[t].length; i++) { const r = B[t][i]; if ((i && r[0] <= B[t][i - 1][0]) || r[2] < Math.max(r[1], r[4]) - 1e-9 || r[3] > Math.min(r[1], r[4]) + 1e-9) { f.push(`${t} shamlari buzilgan`); break; } }
  const g = new Map(); for (const r of (B.M1 || []).slice(0, -1)) { const k = r[0] - r[0] % 300, q = g.get(k); if (q) { q[0] = Math.max(q[0], r[2]); q[1] = Math.min(q[1], r[3]); q[2] = r[4]; q[3]++; } else g.set(k, [r[2], r[3], r[4], 1]); }
  for (const r of (B.M5 || []).slice(-60, -1)) { const q = g.get(r[0]); if (!q || q[3] !== 5) continue; cmp++; if (Math.abs(q[0] - r[2]) > 0.011 || Math.abs(q[1] - r[3]) > 0.011 || Math.abs(q[2] - r[4]) > 0.011) bad++; }
  if (bad) f.push(`M1 va M5 mos emas (${bad}/${cmp})`); const l = B.M1?.at(-1); if (!l || snap.bid < l[3] - 3 || snap.bid > l[2] + 3) f.push("narx oxirgi M1 shamidan uzoq");
  return { faults: f, compared: cmp, mismatches: bad };
}
// money and distance of one planned trade, with spread, slippage and commission
export function tradeMath(c, snap, cost = { slip: 0.05, commission: 0.06 }) {
  const d = c.dir, dist = (c.entry - c.sl) * d, reward = (c.tp - c.entry) * d, spread = snap.ask - snap.bid, per = snap.symbol.contract, extra = cost.slip + cost.commission + (c.type === 'limit' ? 0 : 0);
  return { dist, reward, rr: reward / dist, rrNet: (reward - cost.commission) / (dist + extra), lossPerLot: per * (dist + spread + 2 * cost.slip), sidesOk: dist > 0 && reward > 0, spread };
}
export function lotFor(c, snap, cfg, left = Infinity) { const m = tradeMath(c, snap), usd = Math.max(0, Math.min(snap.account.balance * cfg.riskPct / 100, cfg.maxRiskUsd, left)), y = snap.symbol, lots = Math.min(cfg.maxLot, Math.floor(usd / m.lossPerLot / y.vol_step + 1e-9) * y.vol_step); return { limitUsd: usd, lots: +lots.toFixed(2), riskUsd: +(lots * m.lossPerLot).toFixed(2), minRiskUsd: +(y.vol_min * m.lossPerLot).toFixed(2) }; }
