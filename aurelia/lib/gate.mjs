// The final word. Deterministic: BUY or SELL only when Claude, the tests, the twelve agents and the risk rules all agree on the same signal. Nothing here can be talked round.
import { encode } from './command.mjs';
const f2 = x => x.toFixed(2);
export function decide({ s, R, C, D, cfg, killed, robot }) {   // robot: the last status.json of AURELIA_Robot, or null
  const no = [], add = (who, why) => no.push({ who, why });
  if (!s.ok) { add("Ma'lumot", s.why); return { action: 'NO TRADE', reasons: no, claude: 'KUTILMOQDA', risk: 'RAD', command: null }; }
  if (s.age > cfg.bridgeStaleSec) add("Ma'lumot", `${s.age.toFixed(0)} soniyadan beri yangilanmagan`); if (s.account.mode !== 'DEMO') add('Hisob', 'DEMO emas'); if (killed) add('Kill Switch', 'yoqilgan');
  if (C.online < C.of) add('Agentlar', `${C.of - C.online} tasi ishlamayapti`); if (!C.sameSnapshot) add('Agentlar', "bir xil vaqtdagi ma'lumotni ishlatmagan");
  if (!robot || !(robot.age <= 5)) add('MT5 robot', 'ulanmagan'); else if (robot.mode !== 'DEMO') add('MT5 robot', 'hisob DEMO emas'); else if (!robot.trade_allowed) add('MT5 robot', 'Algo Trading ochiq emas');
  const c = R.strategy?.data?.best || null; if (!c) add('Strategiya', R.strategy?.reason || "signal yo'q");
  for (const b of C.blocks) if (b.agent !== 'Strategy Analyst' || c) add(b.agent, b.reason);
  const live = D && s.time - D.time <= cfg.decisionSec && s.time >= D.time && !!D.simulated === !!s.simulated; let claude = 'KUTILMOQDA';
  if (!D) add('Claude', "qaror hali yo'q"); else if (!live) add('Claude', `oxirgi qaror eskirgan (${Math.round((s.time - D.time) / 60)} daqiqa oldingi)`); else if (D.decision === 'NO TRADE') { claude = 'RAD'; add('Claude', 'NO TRADE: ' + D.reason); }
  else { const x = D.decision === 'BUY' ? 1 : -1; if (!c || D.signal_id !== c.id) add('Claude', "qaror boshqa yoki yo'q signalga berilgan"); else if (x !== c.dir) add('Claude', "yo'nalish signalga teskari"); else { const d = Math.abs(c.entry - c.sl), off = Math.max(Math.abs(D.sl - c.sl), c.type === 'limit' ? Math.abs(D.entry - c.entry) : 0), rr = Math.abs((D.tp3 - D.entry) / (D.entry - D.sl) - c.rr); if (off > 0.1 * d || rr > 0.15) add('Claude', "Entry, SL yoki TP sinovdan o'tgan signalnikidan farq qiladi"); else claude = 'APPROVED'; } }
  if (c) { const want = c.dir > 0 ? 'BUY' : 'SELL', against = c.dir > 0 ? C.sell : C.buy; if (against.length) add('Kelishmovchilik', `${against.join(', ')} ${want} ga qarshi`); }
  const risk = R.risk?.data?.approved && R.risk.data.signal === c?.id ? 'APPROVED' : 'RAD'; if (c && risk !== 'APPROVED' && !no.some(q => q.who === 'Risk Manager')) add('Risk Manager', "ruxsat bermagan");
  if (no.length) return { action: 'NO TRADE', reasons: no, claude, risk, command: null, signal: c };
  const p = R.risk.data.plan, action = c.dir > 0 ? 'BUY' : 'SELL', entry = c.type === 'limit' ? c.entry : c.dir > 0 ? s.ask : s.bid;
  const fields = { v: 1, symbol: 'XAUUSD', direction: action, type: c.type, entry: f2(entry), sl: f2(c.sl), tp: f2(c.tp), lot: f2(p.lots), risk_usd: f2(p.riskUsd), signal_id: c.id, strategy: c.strategy, timestamp: s.time, expiry: c.expiry, case: D.case, claude: `APPROVED:${action}`, risk_manager: `APPROVED:${c.id}` };
  return { action, reasons: [], claude, risk, signal: c, fields, command: encode(fields) };
}
