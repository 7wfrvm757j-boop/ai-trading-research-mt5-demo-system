// The structured order that goes to the robot: key=value lines and a SHA-256 of everything above it, so a cut or edited file is refused.
import crypto from 'node:crypto';
export const signalId = (strategy, key) => `A-${strategy}-${crypto.createHash('sha256').update(String(key)).digest('hex').slice(0, 10)}`;
const F = ['v', 'symbol', 'direction', 'type', 'entry', 'sl', 'tp', 'lot', 'risk_usd', 'signal_id', 'strategy', 'timestamp', 'expiry', 'case', 'claude', 'risk_manager'];
export const sum = body => crypto.createHash('sha256').update(body, 'ascii').digest('hex');
export function encode(c) { const body = F.map(k => { if (c[k] === undefined || c[k] === null || /[\r\n=]/.test(String(c[k]))) throw new Error('bad field ' + k); return `${k}=${c[k]}\n`; }).join(''); return body + 'sum=' + sum(body) + '\n'; }
export function decode(text) { const i = text.lastIndexOf('sum='); if (i < 0 || text.slice(i + 4).trim() !== sum(text.slice(0, i))) return null; return Object.fromEntries(text.slice(0, i).trim().split('\n').map(l => [l.slice(0, l.indexOf('=')), l.slice(l.indexOf('=') + 1)])); }
