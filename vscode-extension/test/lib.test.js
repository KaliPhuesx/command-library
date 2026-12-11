const assert = require('assert');
const fs = require('fs'), os = require('os'), path = require('path');
const lib = require('../lib');
const file = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'cl-')), 'library.json');

const a = lib.add(file, { title: 'Pretty log', text: 'git log --oneline', tool: 'Git' });
lib.add(file, { title: 'Guard', text: 'guard let x = x else { return }', tool: 'swift', kind: 'snippet' });
let data = lib.read(file);
assert.strictEqual(data.items.length, 2);
assert.strictEqual(a.tool, 'git');
assert.deepStrictEqual(lib.search(data, 'git log').map(i => i.title), ['Pretty log']);
assert.strictEqual(lib.search(data, 'docker').length, 0);
assert.strictEqual(lib.search(data, '', { kind: 'snippet' }).length, 1);

lib.recordUse(file, a.id);
data = lib.read(file);
assert.strictEqual(data.items.find(i => i.id === a.id).useCount, 1);

// Dates must have no fractional seconds (Swift .iso8601 decoder).
for (const i of data.items) assert.match(i.updatedAt, /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/);

// Concurrent-writer merge: a newer external edit survives our write.
const ext = JSON.parse(fs.readFileSync(file));
ext.items[0].title = 'Edited elsewhere'; ext.items[0].updatedAt = '2999-01-01T00:00:00Z';
fs.writeFileSync(file, JSON.stringify(ext));
lib.add(file, { title: 'Third', text: 't', tool: 'git' });
assert.ok(lib.read(file).items.some(i => i.title === 'Edited elsewhere'));
assert.strictEqual(lib.toolForLanguage('typescriptreact'), 'typescript');
console.log('vscode lib tests passed');
