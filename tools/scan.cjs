const fs = require('fs');
const path = require('path');
const root = path.resolve(__dirname, '..');
const localPath = path.join(root, 'release.local.json');
const local = fs.existsSync(localPath) ? JSON.parse(fs.readFileSync(localPath, 'utf8').replace(/^\uFEFF/, '')) : {};
const host = process.env.ONEFORALL_HOST || local.hostDirectory;
if (!host) throw new Error('Set hostDirectory in release.local.json (see release.local.example.json).');

// Read quoted Lua table keys/values; the Fengari checks below also execute the Lua.
function tokens(s) {
  const out = []; let i = 0;
  while (i < s.length) {
    if (/\s/.test(s[i])) { i++; continue; }
    if (s.slice(i, i + 2) === '--') {
      const m = s.slice(i + 2).match(/^\[(=*)\[/);
      if (m) {
        const end = ']' + m[1] + ']';
        const at = s.indexOf(end, i + 2 + m[0].length);
        if (at < 0) throw new Error('Unterminated Lua comment');
        i = at + end.length;
      } else { const n = s.indexOf('\n', i); i = n < 0 ? s.length : n; }
      continue;
    }
    if (s[i] === '"' || s[i] === "'") {
      const quote = s[i++]; let value = '';
      while (i < s.length && s[i] !== quote) {
        if (s[i] === '\\') { i++; value += ({ n: '\n', r: '\r', t: '\t' })[s[i]] ?? s[i]; i++; }
        else value += s[i++];
      }
      if (i >= s.length) throw new Error('Unterminated Lua string');
      i++; out.push({ type: 's', value }); continue;
    }
    const m = s.slice(i).match(/^[A-Za-z_][A-Za-z_0-9]*/);
    if (m) { out.push({ type: 'id', value: m[0] }); i += m[0].length; }
    else out.push({ type: 'p', value: s[i++] });
  }
  return out;
}
function entries(s) {
  const ts = tokens(s), result = [];
  for (let i = 0; i < ts.length - 4; i++) {
    if (ts[i].value === '[' && ts[i + 1].type === 's' && ts[i + 2].value === ']' && ts[i + 3].value === '=' && ts[i + 4].type === 's') result.push([ts[i + 1].value, ts[i + 4].value]);
  }
  return result;
}
module.exports = { tokens, entries, host, root };
