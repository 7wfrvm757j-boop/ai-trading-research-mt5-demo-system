// Link to AURELIA_Robot in MT5: command.txt out, reply.json and status.json in, plus the KILL file.
import fs from 'node:fs'; import path from 'node:path';
export class Robot {
  constructor(dir) { this.dir = dir; }
  f(n) { return path.join(this.dir, n); }
  json(n) { try { return JSON.parse(fs.readFileSync(this.f(n), 'utf8')); } catch { return null; } }
  send(text) { fs.mkdirSync(this.dir, { recursive: true }); fs.writeFileSync(this.f('command.tmp'), text, 'latin1'); fs.renameSync(this.f('command.tmp'), this.f('command.txt')); }
  get killed() { return fs.existsSync(this.f('KILL')); }
  kill(on) { fs.mkdirSync(this.dir, { recursive: true }); if (on) fs.writeFileSync(this.f('KILL'), new Date().toISOString()); else fs.rmSync(this.f('KILL'), { force: true }); }
  get status() { const j = this.json('status.json'); return j ? { ...j, age: Date.now() / 1000 - j.gmt } : null; }
  get reply() { return this.json('reply.json'); }
}
