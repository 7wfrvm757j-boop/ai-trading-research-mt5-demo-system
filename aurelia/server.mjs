// AURELIA control room: node server.mjs   (127.0.0.1 only, no external packages, DEMO only)
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
import { System } from './lib/system.mjs'; import { TFS } from './lib/snapshot.mjs'; import { AGENTS } from './lib/agents.mjs';
const HERE = path.dirname(fileURLToPath(import.meta.url)), cfg = JSON.parse(fs.readFileSync(path.join(HERE, 'config.json'), 'utf8')), DATA = process.env.AURELIA_DATA || path.join(HERE, 'data'), DIR = process.env.AURELIA_DIR || path.join(process.env.APPDATA || '', 'MetaQuotes', 'Terminal', 'Common', 'Files', 'AURELIA'), PORT = +(process.env.PORT || cfg.port), started = Date.now(), events = [];
fs.mkdirSync(path.join(DATA, 'log'), { recursive: true }); let faults = 0, cycles = 0, state = null, lastLog = '', lastReply = '', lastBar = 0;
const scrub = x => x.replace(/(token|password|parol|api[_-]?key|secret|login)\s*[=:]\s*\S+/gi, '$1=[yashirildi]');
const log = (kind, d) => { try { fs.appendFileSync(path.join(DATA, 'log', new Date().toISOString().slice(0, 10) + '.jsonl'), scrub(JSON.stringify({ at: new Date().toISOString(), kind, ...d })) + '\n'); } catch (e) { console.error('log', e.message); } };
const event = (kind, text) => { events.unshift({ t: Date.now(), kind, text }); events.length = Math.min(events.length, 100); log('event', { type: kind, text }); };
const sys = new System({ bridgeDir: DIR, dataDir: DATA, cfg, onEvent: event });
function trades(deals) {                                        // closed trades of the account, with who opened them
  const D = (deals || []).filter(d => d.sym === undefined || d.sym === '' || d.sym === 'XAUUSD' || d.kind === 'BALANCE'), pos = new Map(), rows = []; for (const d of D) { if (d.kind === 'BALANCE') continue; if (d.entry === 'IN') { pos.set(d.pos, d); continue; } const o = pos.get(d.pos), m = o?.magic ?? d.magic; rows.push({ t: d.t, side: o?.kind || (d.kind === 'BUY' ? 'SELL' : 'BUY'), lots: d.lots, open: o?.price ?? null, close: d.price, usd: +(d.profit + d.costs + (o?.costs || 0)).toFixed(2), by: m === cfg.magic ? 'AURELIA' : m === 0 ? "qo'lda" : 'eski robot' }); }
  const sum = w => { const r = rows.filter(w), win = r.filter(x => x.usd > 0); return { n: r.length, win: win.length, usd: +r.reduce((a, x) => a + x.usd, 0).toFixed(2) }; }; return { rows: rows.slice(-40).reverse(), own: sum(r => r.by === 'AURELIA'), all: sum(() => true) };
}
const who = p => p.magic === cfg.magic ? 'AURELIA' : p.magic === 0 ? "qo'lda" : 'eski robot';
function tick() {
  const P = sys.pass(), { s, R, C, D, G, robot, reply } = P; cycles++; const L = sys.reader.json('live.json'), a = Object.values(R).map(({ data, ...r }) => r), q = R.strategy.data, key = G.action + G.reasons.map(r => r.who).join() + C.online;
  if (key !== lastLog || (s.ok && s.bars.M5.at(-1)[0] !== lastBar)) { log('decision', { snapshot: s.id || null, bid: s.bid, action: G.action, reasons: G.reasons, claude: G.claude, risk: G.risk, agents: Object.fromEntries(a.map(r => [r.id, `${r.status} ${r.stance} | ${r.summary}`])) }); if (key !== lastLog) event(G.action === 'NO TRADE' ? 'info' : 'signal', `${G.action}${G.reasons.length ? ': ' + G.reasons.slice(0, 3).map(r => r.who).join(', ') : ''}`); lastLog = key; if (s.ok) lastBar = s.bars.M5.at(-1)[0]; }
  if (reply && reply.id + reply.gmt !== lastReply) { if (lastReply || Date.now() / 1000 - reply.gmt < 60) event(reply.status === 'REFUSED' || reply.status === 'FAILED' ? 'alarm' : 'order', `Robot javobi: ${reply.status} ${reply.why || ''} (${reply.id})`); lastReply = reply.id + reply.gmt; }
  state = { now: Date.now(), up: Math.round((Date.now() - started) / 1000), cycles, faults, simulated: !!(s.simulated ?? L?.simulated), live: s.ok, tickFresh: s.ok && s.tickAge <= cfg.tickStaleSec, why: s.ok ? null : s.why, age: s.age, snapshot: s.id || null, time: s.time || null, price: s.ok ? { bid: s.bid, ask: s.ask, t: s.tickTime } : s.last || null, connected: s.ok ? s.connected : false, session: s.ok ? s.symbol.in_session : null,
    account: L ? { mode: L.account.mode, balance: L.account.balance, equity: L.account.equity } : null, positions: (L?.positions || []).map(p => ({ ...p, by: who(p) })), orders: (L?.orders || []).map(p => ({ ...p, by: who(p) })), agents: a, combined: C, candidates: q?.candidates || [], best: q?.best || null, structure: R.structure.data, levels: R.levels.data, risk: R.risk.data,
    final: { action: G.action, reasons: G.reasons, claude: G.claude, risk: G.risk, signal: G.signal || null, fields: G.fields || null }, claude: { mode: cfg.claude.mode, busy: sys.desk.busy, error: sys.desk.error, waiting: sys.desk.current && (!D || D.case !== sys.desk.current.case) ? sys.desk.current.case : null, decision: D, age: D && s.ok ? s.time - D.time : null, valid: G.claude !== 'KUTILMOQDA' },
    robot: robot && { ...robot, connected: robot.age <= 5 }, reply, sent: sys.sent, killed: sys.robot.killed, oldKill: sys.reader.globalKill, trades: trades(sys.reader.json('deals.json')?.deals), tests: (sys.tests || []).map(({ params, ...t }) => t), events: events.slice(0, 50), limits: cfg };
}
function loop() { try { tick(); } catch (e) { faults++; event('alarm', 'Tizim xatosi: ' + e.message); if (state) state = { ...state, now: Date.now(), faults, final: { action: 'NO TRADE', reasons: [{ who: 'Tizim', why: e.message }], claude: 'KUTILMOQDA', risk: 'RAD', signal: null } }; } setTimeout(loop, 800); }
const FILES = { '/': ['index.html', 'text/html'], '/app.js': ['app.js', 'text/javascript'], '/style.css': ['style.css', 'text/css'] }, hosts = new Set([`127.0.0.1:${PORT}`, `localhost:${PORT}`]);
const body = q => new Promise((res, rej) => { let b = ''; q.on('data', x => { b += x; if (b.length > 200000) { rej(new Error('katta')); q.destroy(); } }); q.on('end', () => res(b)); q.on('error', rej); });
http.createServer(async (q, r) => {
  const u = new URL(q.url, 'http://x'), send = (c, b, t = 'application/json') => { r.writeHead(c, { 'content-type': t + '; charset=utf-8', 'cache-control': 'no-store', 'x-content-type-options': 'nosniff', 'x-frame-options': 'DENY', 'content-security-policy': "default-src 'self'; style-src 'self' 'unsafe-inline'" }); r.end(typeof b === 'string' || Buffer.isBuffer(b) ? b : JSON.stringify(b)); };
  try {
    if (!hosts.has(q.headers.host)) return send(403, { error: 'host' });                    // only this computer's own address
    if (q.method === 'POST') {
      if (q.headers['x-aurelia'] !== '1' || (q.headers.origin && !hosts.has(q.headers.origin.replace('http://', '')))) return send(403, { error: 'origin' });
      if (u.pathname === '/api/kill') { const on = u.searchParams.get('on') !== '0'; sys.robot.kill(on); event(on ? 'alarm' : 'ok', on ? 'KILL SWITCH yoqildi' : "Kill Switch o'chirildi"); return send(200, { killed: sys.robot.killed }); }
      if (u.pathname === '/api/case') { const k = sys.openCase(); if (!k) return send(409, { error: state?.why || "ma'lumot yo'q" }); event('claude', 'Holat Claude uchun tayyorlandi'); if (cfg.claude.mode === 'cli') sys.call(); return send(200, k); }
      if (u.pathname === '/api/decide') { let d; try { d = JSON.parse(await body(q)); } catch { return send(400, { errors: ['JSON emas'] }); } const e = sys.submit(d, 'Claude Code sessiyasi'); return send(e.length ? 400 : 200, { errors: e }); }
      return send(404, {});
    }
    if (u.pathname === '/api/state') return send(state ? 200 : 503, state || {});
    if (u.pathname === '/api/bars') { const t = u.searchParams.get('tf'); if (!TFS.includes(t)) return send(400, {}); return send(200, { tf: t, bars: (sys.reader.json(`bars_${t}.json`)?.bars || []).slice(-260) }); }
    const f = FILES[u.pathname]; if (f) return send(200, fs.readFileSync(path.join(HERE, 'public', f[0])), f[1]); send(404, {});
  } catch (e) { faults++; send(500, { error: 'ichki xato' }); log('http', { error: e.message }); }
}).listen(PORT, '127.0.0.1', () => { console.log(`AURELIA http://127.0.0.1:${PORT}`); event('ok', 'Tizim ishga tushdi'); if (AGENTS.length !== 12) throw new Error('12 agent kerak'); loop(); });
