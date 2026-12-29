// Every setup that appeared today and why it became a trade or not. Kept on disk, so a restart loses nothing. Reads the results only; it decides nothing.
import fs from 'node:fs'; import path from 'node:path';
export class Opps {
  constructor(dir) { this.file = path.join(dir, 'opportunities.json'); try { this.s = JSON.parse(fs.readFileSync(this.file, 'utf8')); } catch { this.s = { date: null, list: [] }; } }
  step(s, R, G) {
    if (!s.ok) return this.s.list; const date = new Date(s.time * 1000).toISOString().slice(0, 10), was = JSON.stringify(this.s); if (this.s.date !== date) this.s = { date, list: [] }; const q = R.strategy?.data;
    for (const c of q?.candidates || []) {
      let o = this.s.list.find(x => x.id === c.id); if (!o) this.s.list.push(o = { id: c.id, t: s.time, strategy: c.strategy, dir: c.dir, type: c.type, entry: c.entry, sl: c.sl, tp: c.tp, sent: false, why: [] }); if (o.sent) continue;
      if (G.signal?.id === c.id && G.action !== 'NO TRADE') { o.sent = true; o.why = []; continue; }
      o.why = c.passed || c.trial ? q.best?.id === c.id ? G.reasons.map(r => `${r.who}: ${r.why}`) : ['shu paytda boshqa signal tanlangan'] : ["8/8 sinovdan o'tmagan, DEMO istisnosi yopiq"];
    }
    if (JSON.stringify(this.s) !== was) { fs.writeFileSync(this.file + '.tmp', JSON.stringify(this.s)); fs.renameSync(this.file + '.tmp', this.file); } return this.s.list;
  }
}
