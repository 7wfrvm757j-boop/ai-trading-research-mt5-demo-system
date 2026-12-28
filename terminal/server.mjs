// XAUUSD terminal: node server.mjs   (listens on 127.0.0.1 only, no external packages, sends no orders)
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
import { Bridge, TFS } from './lib/bridge.mjs'; import { Paper } from './lib/paper.mjs'; import { cycle, AGENTS, explainImpulse } from './lib/agents.mjs'; import { dailyReport } from './lib/report.mjs';
const HERE = path.dirname(fileURLToPath(import.meta.url)), cfg = JSON.parse(fs.readFileSync(path.join(HERE, 'config.json'), 'utf8')), DATA = process.env.TERMINAL_DATA || path.join(HERE, 'data');
const DIR = process.env.AURELIA_DIR || path.join(process.env.APPDATA || '', 'MetaQuotes', 'Terminal', 'Common', 'Files', 'AURELIA'), PORT = +(process.env.PORT || cfg.port);
const load = f => { try { return JSON.parse(fs.readFileSync(path.join(DATA, f), 'utf8')); } catch { return null; } }; fs.mkdirSync(path.join(DATA, 'log'), { recursive: true });
const bridge = new Bridge(DIR), paper = new Paper(path.join(DATA, 'paper.json'), cfg.paperStart), started = Date.now();
const s = { cfg, paper, cands: [], logBars: 0, research: load('research.json'), rates: load('rates.json'), replay: load('replay.json'), logFile: '', askBroker: c => { try { return bridge.check(c); } catch { return null; } } };
const events = []; let state = {}, day = '', lastSay = '', lastErr = 0, cycles = 0, faults = 0;
const scrub = x => String(x).replace(/\b\d{6,}:[\w-]{20,}\b/g, '[token]').replace(/(token|password|parol|api[_-]?key|secret|login)\s*[=:]\s*\S+/gi, '$1=[yashirildi]');
function log(kind, data) { const f = path.join(DATA, 'log', new Date().toISOString().slice(0, 10) + '.jsonl'); s.logFile = path.basename(f); try { fs.appendFileSync(f, scrub(JSON.stringify({ at: new Date().toISOString(), kind, ...data })) + '\n'); } catch (e) { if (Date.now() - lastErr > 60000) { lastErr = Date.now(); console.error('log', e.message); } } }
function event(kind, text) { events.unshift({ t: Date.now(), kind, text }); events.length = Math.min(events.length, 200); log('event', { type: kind, text }); if (kind === 'alarm' || kind === 'signal') telegram(text); }
// Telegram stays off until the user puts both variables on this computer; the values are never logged
const TG = { token: process.env.TELEGRAM_BOT_TOKEN, chat: process.env.TELEGRAM_CHAT_ID }, tgSent = new Map();
async function telegram(text) { if (!TG.token || !TG.chat || Date.now() - (tgSent.get(text) || 0) < 600000) return; tgSent.set(text, Date.now()); try { const r = await fetch(`https://api.telegram.org/bot${TG.token}/sendMessage`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify({ chat_id: TG.chat, text: 'XAUUSD terminal: ' + text }), signal: AbortSignal.timeout(8000) }); if (!r.ok) log('telegram', { status: r.status }); } catch { log('telegram', { status: 'xato' }); } }

const slimCand = c => c && { id: c.id, strategy: c.strategy, name: c.name, dir: c.dir, type: c.type, entry: c.entry, sl: c.sl, tps: c.tps, rr: c.rr, rrNet: c.rrNet, lots: c.lots, riskUsd: c.riskUsd, riskPct: c.riskPct, why: c.why, T: c.T, expires: c.expires, tf: c.tf, level: c.level, gates: c.gates, blocks: c.blocks, review: c.review, consensus: c.consensus, kind: c.done };
function tick() {
  s.snap = bridge.read(); s.killed = bridge.killed; cycle(s); cycles++; for (const e of s.events) event(e.kind, e.text);
  const d = s.decision, L = s.live, key = d.action + (d.signal?.id || '') + (d.candidate?.id || '') + (d.reason[0] || '').split(':')[0]; if (d.signal && key !== lastSay) event('signal', `${d.action} XAUUSD ${d.signal.entry} SL ${d.signal.sl} (${d.signal.strategy})`);
  if (s.newBar || key !== lastSay) log('analysis', { decision: d.action, price: s.tick, bar: s.T, reason: d.reason, signal: slimCand(d.signal), candidate: slimCand(d.candidate), agents: Object.fromEntries(Object.values(s.status).map(a => [a.id, a.status + ' | ' + a.say])) }); lastSay = key;
  if (L) { const k = new Date(L.server_time * 1000).toISOString().slice(0, 10); if (day && k !== day) { writeReport(day); } day = k; }
  const P = paper.s, sim = !!L?.simulated;
  state = { now: Date.now(), up: Math.round((Date.now() - started) / 1000), cycles, faults, dataKind: !L ? 'YO\'Q' : sim ? 'SIMULYATSIYA' : 'REAL (MT5 demo server)', market: s.market && s.bridgeAge <= cfg.bridgeStaleSec, bridgeAge: Number.isFinite(s.bridgeAge) ? +s.bridgeAge.toFixed(1) : null, killed: s.killed, barT: s.barT || 0,
    live: L && { server_time: L.server_time, tick: s.tick, connected: L.connected, ping: L.ping_ms, account: L.account, symbol: L.symbol, positions: L.positions, orders: L.orders, build: L.build, demo_execution: L.demo_execution },
    agents: AGENTS.map(([id]) => s.status[id]), decision: { ...d, signal: slimCand(d.signal), candidate: slimCand(d.candidate) }, cands: s.cands.map(slimCand), out: { ...s.out, scanner: s.out.scanner && { ...s.out.scanner, impulses: s.out.scanner.impulses.map(m => explainImpulse(m, s)) } },
    paper: { start: P.start, balance: P.balance, equity: paper.equity, open: P.open.filter(o => o.kind === 'paper'), shadows: P.open.filter(o => o.kind === 'shadow').length, closed: P.closed.slice(-40).reverse(), curve: P.curve.slice(-400) }, deals: closedDeals(), events: events.slice(0, 60), rates: s.rates, telegram: !!(TG.token && TG.chat), limits: cfg };
}
function closedDeals() {
  const D = s.snap?.deals || [], pos = new Map(); let bal = D.filter(d => d.kind === 'BALANCE').reduce((a, d) => a + d.profit, 0); const curve = [[D[0]?.t || 0, bal]], rows = [];
  for (const d of D) { if (d.kind === 'BALANCE') continue; const net = d.profit + d.costs; bal += net; if (d.entry === 'IN') { pos.set(d.pos, d); if (net) curve.push([d.t, +bal.toFixed(2)]); } else { const o = pos.get(d.pos); rows.push({ t: d.t, side: o?.kind || (d.kind === 'BUY' ? 'SELL' : 'BUY'), lots: d.lots, open: o?.price ?? null, close: d.price, usd: +(net + (o?.costs || 0)).toFixed(2), by: (o?.magic ?? d.magic) === 0 ? "qo'lda" : 'robot' }); curve.push([d.t, +bal.toFixed(2)]); } }
  return { rows: rows.slice(-25).reverse(), curve };
}
function writeReport(k) { try { const f = path.join(DATA, 'reports'); fs.mkdirSync(f, { recursive: true }); fs.writeFileSync(path.join(f, k + '.md'), dailyReport(k, s, state, events)); event('ok', `Kunlik hisobot yozildi: ${k}`); } catch (e) { event('alarm', 'Hisobot yozilmadi: ' + e.message); } }
function loop() { try { tick(); } catch (e) { faults++; event('alarm', 'Terminal xatosi: ' + e.message); state = { ...state, now: Date.now(), faults, decision: { action: 'NO TRADE', signal: null, candidate: null, reason: ['Terminal xatosi: ' + e.message], at: 0 } }; } setTimeout(loop, 700); }

const FILES = { '/': ['index.html', 'text/html'], '/app.js': ['app.js', 'text/javascript'], '/style.css': ['style.css', 'text/css'] }, hosts = new Set([`127.0.0.1:${PORT}`, `localhost:${PORT}`]);
http.createServer((q, r) => {
  const u = new URL(q.url, 'http://x'), send = (c, b, t = 'application/json') => { r.writeHead(c, { 'content-type': t + '; charset=utf-8', 'cache-control': 'no-store', 'x-content-type-options': 'nosniff', 'x-frame-options': 'DENY', 'content-security-policy': "default-src 'self'; style-src 'self' 'unsafe-inline'" }); r.end(b); };
  if (!hosts.has(q.headers.host)) return send(403, '{"error":"host"}');                                   // only this computer's own address, so a web page cannot reach it by a renamed domain
  if (q.method === 'POST') { if (q.headers['x-terminal'] !== '1' || (q.headers.origin && !hosts.has(q.headers.origin.replace('http://', '')))) return send(403, '{"error":"origin"}');
    if (u.pathname === '/api/kill') { const on = u.searchParams.get('on') === '1'; bridge.kill(on); event(on ? 'alarm' : 'ok', on ? "FAVQULODDA TO'XTATISH yoqildi" : "Favqulodda to'xtatish o'chirildi"); return send(200, JSON.stringify({ killed: bridge.killed })); }
    if (u.pathname === '/api/report') { writeReport(day || new Date().toISOString().slice(0, 10)); return send(200, '{"ok":true}'); } return send(404, '{}'); }
  if (u.pathname === '/api/state') return send(200, JSON.stringify(state));
  if (u.pathname === '/api/bars') { const t = u.searchParams.get('tf'); if (!TFS.includes(t)) return send(400, '{}'); return send(200, JSON.stringify({ tf: t, bars: (s.snap?.bars[t] || []).slice(-(+u.searchParams.get('n') || 160)) })); }
  if (u.pathname === '/api/research') return send(200, JSON.stringify({ ...(s.research || {}), rates: s.rates, replay: s.replay }));
  const f = FILES[u.pathname]; if (f) return send(200, fs.readFileSync(path.join(HERE, 'public', f[0])), f[1]); send(404, '{}');
}).listen(PORT, '127.0.0.1', () => { console.log(`XAUUSD terminal http://127.0.0.1:${PORT}`); event('ok', 'Terminal ishga tushdi'); loop(); });
