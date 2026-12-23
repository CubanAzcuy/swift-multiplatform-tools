// The phone's name and a Run button in VS Code's bottom bar. The work is done by compose-android and the app's own tasks.
const vscode = require('vscode'), { execFile } = require('child_process')

let phone, tool
async function task() { return (await vscode.tasks.fetchTasks()).find(t => t.name === 'Android: run') }
/** compose-android itself: the app's Run task knows where it is. */
async function find() {
  if (tool) return tool
  const t = await task(), root = vscode.workspace.workspaceFolders?.[0]?.uri.fsPath
  const p = t?.execution?.process
  if (p) tool = p.replace('${workspaceFolder}', root)
  return tool
}
async function ask(...args) {
  const t = await find()
  if (!t) throw new Error('This folder has no "Android: run" task.')
  return new Promise((ok, no) => execFile(t, args, { timeout: 15000 }, (e, out, err) => e ? no(new Error((err || e.message).replace(/\x1b\[[0-9;]*m/g, '').trim())) : ok(out)))
}
async function list() {
  return (await ask('devices')).split('\n').filter(Boolean).map(l => { const [serial, name, picked] = l.split('\t'); return { serial, name, picked: picked === 'picked' } })
}
const wireless = s => /:\d+$|_adb-tls-connect/.test(s) ? 'Wi-Fi' : s.startsWith('emulator-') ? 'emulator' : 'USB'
let busy = false
async function refresh() {
  if (busy) return
  busy = true
  try {
    const all = await list(), used = all.find(d => d.picked) || (all.length === 1 ? all[0] : undefined)
    phone.text = '$(device-mobile) ' + (used ? used.name : all.length ? 'Pick a phone' : 'No phone')
    phone.tooltip = used ? `The app runs on ${used.name} (${wireless(used.serial)}). Click for another.` : 'Click to pick where the app runs.'
  } catch (e) { phone.text = '$(device-mobile) No phone'; phone.tooltip = e.message }
  busy = false
}
async function pick() {
  try {
    const q = list().then(all => {
      if (!all.length) vscode.window.showInformationMessage('No phone or emulator is connected. Turn on USB debugging and plug one in.')
      return all.map(d => ({ label: (d.picked ? '$(check) ' : '$(device-mobile) ') + d.name, description: wireless(d.serial), detail: d.serial, serial: d.serial }))
    })
    const one = await vscode.window.showQuickPick(q, { placeHolder: 'Which phone should the app run on?' })
    if (!one) return false
    await ask('device', one.serial); await refresh(); return true
  } catch (e) { vscode.window.showErrorMessage(e.message); return false }
}
async function run() {
  const all = await list().catch(() => [])
  if (all.length > 1 && !all.some(d => d.picked) && !await pick()) return
  const t = await task()
  if (t) await vscode.tasks.executeTask(t); else vscode.window.showErrorMessage('This folder has no "Android: run" task.')
}
exports.activate = context => {
  phone = vscode.window.createStatusBarItem('phone', vscode.StatusBarAlignment.Left, 101); phone.name = 'Android phone'; phone.command = 'composeAndroid.pick'
  phone.text = '$(device-mobile) …'; phone.show()
  const play = vscode.window.createStatusBarItem('run', vscode.StatusBarAlignment.Left, 100); play.name = 'Android: Run'; play.text = '$(play) Run'; play.tooltip = 'Build and run on this phone (Cmd-Shift-B)'
  play.command = 'composeAndroid.run'; play.show()
  // Phones come and go; look when it matters.
  const timer = setInterval(() => { if (vscode.window.state.focused) refresh() }, 10000)
  context.subscriptions.push(phone, play, vscode.commands.registerCommand('composeAndroid.pick', pick), vscode.commands.registerCommand('composeAndroid.run', run),
    vscode.window.onDidChangeWindowState(s => { if (s.focused) refresh() }), vscode.tasks.onDidEndTask(refresh), { dispose: () => clearInterval(timer) })
  refresh()
}
