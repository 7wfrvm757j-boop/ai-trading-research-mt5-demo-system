// One pass of the whole system: snapshot -> twelve agents -> combination -> Claude's decision -> gate -> one command to the robot.
import fs from 'node:fs'; import path from 'node:path';
import { Reader, takeSnapshot } from './snapshot.mjs'; import { runAgents, combine } from './agents.mjs'; import { Desk, buildCase, askCli } from './chief.mjs'; import { decide } from './gate.mjs'; import { Robot } from './robot.mjs'; import { loadTests } from './tests.mjs'; import { experiment } from './experiment.mjs';
export class System {
  constructor({ bridgeDir, dataDir, cfg, tests, onEvent = () => { }, ask = askCli }) {
    fs.mkdirSync(dataDir, { recursive: true }); Object.assign(this, { cfg, dataDir, onEvent, ask }); this.reader = new Reader(bridgeDir); this.robot = new Robot(path.join(bridgeDir, 'bot')); this.desk = new Desk(path.join(dataDir, 'claude')); this.tests = tests !== undefined ? tests : loadTests(dataDir);
    this.usedFile = path.join(dataDir, 'used.json'); try { this.used = new Set(JSON.parse(fs.readFileSync(this.usedFile, 'utf8'))); } catch { this.used = new Set(); } this.held = null; this.asked = new Set(); this.inject = null; this.sent = null;
  }
  get killed() { return this.robot.killed || this.reader.globalKill; }
  pass(now = Date.now()) {
    const s = takeSnapshot(this.reader, now, this.cfg.bridgeStaleSec); if (!s.ok && s.why === 'shamlar hali moslashmagan' && this.last && now - this.lastAt < 6000) return this.last;      // the seven bar files are written one after another
    const X = this.trial = experiment(this.dataDir, s), auto = X.on || this.cfg.claude.mode === 'cli', killed = this.killed, robot = this.robot.status, R = runAgents(s, { cfg: this.cfg, trial: X.strategies, tests: this.tests, killed, used: this.used, held: this.held, inject: this.inject }), C = combine(R, s), D = this.desk.decision, G = decide({ s, R, C, D, cfg: this.cfg, killed, robot }), best = R.strategy.data?.best || null;
    if (best?.type === 'limit') this.held = best; else if (this.held && s.ok && s.time >= this.held.expiry) this.held = null;
    if (best && !this.used.has(best.id) && !this.asked.has(best.id) && (!auto || (!this.desk.busy && G.reasons.every(r => r.who === 'Claude')))) {      // the automatic call is spent only when nothing but Claude is missing
      this.asked.add(best.id); this.openCase(s, R, C); this.onEvent('signal', `${best.trial ? 'DEMO tajriba signali' : "Sinovdan o'tgan signal"}: ${best.id}. Claude qarori kutilmoqda`); if (auto) this.call(); }
    if (G.command) { this.used.add(best.id); fs.writeFileSync(this.usedFile, JSON.stringify([...this.used].slice(-500))); this.robot.send(G.command); this.sent = { at: now, id: best.id, fields: G.fields }; try { fs.appendFileSync(path.join(this.dataDir, 'orders.jsonl'), JSON.stringify({ at: now, trial: !!best.trial, spread: +(s.ask - s.bid).toFixed(2), balance: s.account.balance, ...G.fields }) + '\n'); } catch { } this.onEvent('order', `Robotga buyruq: ${G.action} ${G.fields.lot} lot, SL ${G.fields.sl}, TP ${G.fields.tp}, ${best.id}`); }
    this.lastAt = now; return (this.last = { s, R, C, D, G, killed, robot, reply: this.robot.reply });
  }
  openCase(s = this.last?.s, R = this.last?.R, C = this.last?.C) { if (!s?.ok) return null; return this.desk.open(buildCase(s, R, C, this.tests, this.cfg)); }
  submit(d, by) { const e = this.desk.submit(d, by); this.onEvent(e.length ? 'alarm' : 'claude', e.length ? 'Claude javobi qabul qilinmadi: ' + e.join('; ') : `Claude qarori: ${d.decision}`); return e; }
  async call() { if (this.desk.busy) return; this.desk.busy = true; this.desk.error = null; try { const e = this.submit(await this.ask(this.desk.current, this.cfg.claude), 'Claude Code CLI'); if (e.length) this.desk.error = e.join('; '); } catch (x) { this.desk.error = x.message; this.onEvent('alarm', x.message); } finally { this.desk.busy = false; } }
}
