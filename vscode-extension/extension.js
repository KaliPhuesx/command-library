const vscode = require('vscode');
const lib = require('./lib');

const file = () => vscode.workspace.getConfiguration('commandLibrary').get('libraryPath') || lib.defaultPath();

async function pick(kindFilter) {
  const editor = vscode.window.activeTextEditor;
  const tool = editor ? lib.toolForLanguage(editor.document.languageId) : undefined;
  const data = lib.read(file());
  const qp = vscode.window.createQuickPick();
  qp.matchOnDescription = qp.matchOnDetail = false; // we rank ourselves
  qp.placeholder = 'Search commands (current language ranks first)';
  const refresh = q => {
    let items = lib.search(data, q, { kind: kindFilter });
    // Boost current language when the query is empty or ties.
    if (tool) items = [...items.filter(i => i.tool === tool), ...items.filter(i => i.tool !== tool)];
    qp.items = items.map(i => ({
      label: (i.isFavorite ? '$(star-full) ' : '') + i.title,
      description: `${i.tool} · ${i.kind}`,
      detail: i.text.split('\n')[0],
      item: i,
    }));
  };
  refresh('');
  qp.onDidChangeValue(refresh);
  return new Promise(resolve => {
    qp.onDidAccept(() => { resolve(qp.selectedItems[0]?.item); qp.hide(); });
    qp.onDidHide(() => { resolve(undefined); qp.dispose(); });
    qp.show();
  });
}

async function use(item) {
  const editor = vscode.window.activeTextEditor;
  if (item.kind === 'snippet' && editor) {
    // Insert as plain text; escape so "$1"/"${...}" in code is not treated as snippet syntax.
    await editor.edit(b => editor.selections.forEach(s => b.replace(s, item.text)));
    vscode.window.setStatusBarMessage(`Inserted "${item.title}"`, 2500);
  } else {
    await vscode.env.clipboard.writeText(item.text);
    vscode.window.setStatusBarMessage(`Copied "${item.title}"`, 2500);
    if (item.kind === 'terminal' && vscode.workspace.getConfiguration('commandLibrary').get('sendToTerminal')) {
      const t = vscode.window.activeTerminal || vscode.window.createTerminal();
      t.show(); t.sendText(item.text, false); // never auto-run; user presses Enter
    }
  }
  lib.recordUse(file(), item.id);
}

async function save() {
  const editor = vscode.window.activeTextEditor;
  const sel = editor && !editor.selection.isEmpty ? editor.document.getText(editor.selection) : '';
  const text = sel || await vscode.window.showInputBox({ prompt: 'Command text' });
  if (!text) return;
  const title = await vscode.window.showInputBox({ prompt: 'Title', value: text.split('\n')[0].slice(0, 60) });
  if (!title) return;
  const tool = await vscode.window.showInputBox({ prompt: 'Language / tool',
    value: sel && editor ? lib.toolForLanguage(editor.document.languageId) : '' });
  if (!tool) return;
  const kind = sel ? ((await vscode.window.showQuickPick(['snippet', 'terminal'], { placeHolder: 'Kind' })) || 'snippet') : 'terminal';
  lib.add(file(), { title, text, tool, kind });
  vscode.window.setStatusBarMessage(`Saved "${title}"`, 2500);
}

exports.activate = ctx => {
  const reg = (id, fn) => ctx.subscriptions.push(vscode.commands.registerCommand(id, fn));
  reg('commandLibrary.search', async () => { const i = await pick(); if (i) await use(i); });
  reg('commandLibrary.searchTerminal', async () => { const i = await pick('terminal'); if (i) await use(i); });
  reg('commandLibrary.saveSelection', save);
};
exports.deactivate = () => {};
