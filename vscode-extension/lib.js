// Pure library logic, mirrors CommandLibraryKit. No vscode dependency so it is testable with node.
const fs = require('fs');
const os = require('os');
const path = require('path');
const crypto = require('crypto');

function defaultPath() {
  if (process.env.COMMANDLIBRARY_PATH) return process.env.COMMANDLIBRARY_PATH;
  const icloud = path.join(os.homedir(), 'Library/Mobile Documents/iCloud~com~commandlibrary/Documents/library.json');
  if (fs.existsSync(path.dirname(icloud))) return icloud;
  return path.join(os.homedir(), '.commandlibrary/library.json');
}

// Swift's .iso8601 decoder rejects fractional seconds, so strip them.
const now = () => new Date().toISOString().replace(/\.\d{3}Z$/, 'Z');

function read(file) {
  if (!fs.existsSync(file)) return { version: 1, items: [] };
  return JSON.parse(fs.readFileSync(file, 'utf8'));
}

function merge(a, b) {
  const map = new Map(a.items.map(i => [i.id, i]));
  for (const o of b.items) {
    const m = map.get(o.id);
    if (!m || o.updatedAt > m.updatedAt) map.set(o.id, o);
  }
  return { version: 1, items: [...map.values()].sort((x, y) => x.title.toLowerCase().localeCompare(y.title.toLowerCase())) };
}

// Re-read disk, apply change, merge, atomic write (keeps Swift apps' edits).
function mutate(file, change) {
  const lib = read(file);
  change(lib);
  const merged = merge(lib, read(file));
  fs.mkdirSync(path.dirname(file), { recursive: true });
  const tmp = file + '.' + process.pid + '.tmp';
  fs.writeFileSync(tmp, JSON.stringify(merged, null, 2));
  fs.renameSync(tmp, file);
  return merged;
}

const live = lib => lib.items.filter(i => !i.deleted);
const rank = (a, b) =>
  (b.isFavorite - a.isFavorite) || (b.useCount - a.useCount) ||
  ((b.lastUsedAt || b.updatedAt) > (a.lastUsedAt || a.updatedAt) ? 1 : -1);

function search(lib, query = '', { tool, kind } = {}) {
  const terms = query.toLowerCase().split(/\s+/).filter(Boolean);
  let pool = live(lib);
  if (tool) pool = pool.filter(i => i.tool === tool.toLowerCase());
  if (kind) pool = pool.filter(i => i.kind === kind);
  if (!terms.length) return pool.sort(rank);
  const scored = [];
  for (const i of pool) {
    let total = 0, ok = true;
    for (const t of terms) {
      let s = 0;
      if (i.title.toLowerCase().includes(t)) s += 10;
      if (i.tool.includes(t)) s += 6;
      if (i.text.toLowerCase().includes(t)) s += 3;
      if ((i.notes || '').toLowerCase().includes(t)) s += 1;
      if (!s) { ok = false; break; }
      total += s;
    }
    if (ok) scored.push([i, total]);
  }
  return scored.sort((x, y) => (y[1] - x[1]) || rank(x[0], y[0])).map(x => x[0]);
}

function newItem({ title, text, kind = 'terminal', tool, notes = '' }) {
  return { id: crypto.randomUUID().toUpperCase(), title, text, kind, tool: tool.toLowerCase(), notes,
    isFavorite: false, useCount: 0, updatedAt: now(), deleted: false };
}

function recordUse(file, id) {
  return mutate(file, lib => {
    const i = lib.items.find(x => x.id === id);
    if (i) { i.useCount += 1; i.lastUsedAt = now(); i.updatedAt = i.lastUsedAt; }
  });
}

function add(file, fields) {
  const item = newItem(fields);
  mutate(file, lib => lib.items.push(item));
  return item;
}

// Map VS Code languageId to a library tool name.
const langToTool = { typescriptreact: 'typescript', javascriptreact: 'javascript', shellscript: 'shell', plaintext: 'general', dockerfile: 'docker', 'objective-c': 'c', sql: 'sql', postgres: 'sql' };
const toolForLanguage = id => langToTool[id] || id;

module.exports = { defaultPath, read, mutate, search, add, recordUse, toolForLanguage, now, merge, live };
