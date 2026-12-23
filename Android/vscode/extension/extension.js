// The phone's name, a Run and a Debug button in VS Code's bottom bar. The work is done by compose-android and the app's own tasks.
const vscode = require('vscode'), { execFile, spawn } = require('child_process')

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
// Building for the debugger takes a while, and what it says belongs in a window.
let output
function prepare(t, root) {
  output ??= vscode.window.createOutputChannel('Android debugger')
  output.clear()
  return vscode.window.withProgress({ location: vscode.ProgressLocation.Notification, title: 'Building the app for the debugger…', cancellable: true }, (_, cancel) => new Promise((ok, no) => {
    const child = spawn(t, ['debug-prep'], { cwd: root })
    let json = ''
    child.stdout.on('data', d => json += d)
    child.stderr.on('data', d => output.append(d.toString().replace(/\x1b\[[0-9;]*m/g, '')))
    cancel.onCancellationRequested(() => child.kill())
    child.on('error', no)
    child.on('close', code => { try { if (code) throw new Error(); ok(JSON.parse(json)) } catch { output.show(); no(new Error('The app could not be made ready. See "Android debugger" under Output.')) } })
  }))
}
let adapter
const debugConfig = { type: 'compose-android', request: 'attach', name: 'Android: debug' }
const provider = {
  provideDebugConfigurations: () => [debugConfig],
  async resolveDebugConfiguration(folder, config) {
    try {
      const t = await find()
      if (!t) throw new Error('This folder has no "Android: run" task.')
      const all = await list()
      if (all.length > 1 && !all.some(d => d.picked) && !await pick()) return
      await vscode.workspace.saveAll()
      const { adapter: path, ...commands } = await prepare(t, (folder || vscode.workspace.workspaceFolders[0]).uri.fsPath)
      adapter = path
      return { ...debugConfig, ...config, ...commands }
    } catch (e) { vscode.window.showErrorMessage(e.message) }
  }
}
function debug() { vscode.debug.startDebugging(vscode.workspace.workspaceFolders?.[0], debugConfig) }
exports.activate = context => {
  phone = vscode.window.createStatusBarItem('phone', vscode.StatusBarAlignment.Left, 101); phone.name = 'Android phone'; phone.command = 'composeAndroid.pick'
  phone.text = '$(device-mobile) …'; phone.show()
  const play = vscode.window.createStatusBarItem('run', vscode.StatusBarAlignment.Left, 100); play.name = 'Android: Run'; play.text = '$(play) Run'; play.tooltip = 'Build and run on this phone (Cmd-Shift-B)'
  play.command = 'composeAndroid.run'; play.show()
  const bug = vscode.window.createStatusBarItem('debug', vscode.StatusBarAlignment.Left, 99); bug.name = 'Android: Debug'; bug.text = '$(debug-alt) Debug'; bug.tooltip = 'Build, start and attach the debugger'
  bug.command = 'composeAndroid.debug'; bug.show()
  context.subscriptions.push(bug, vscode.commands.registerCommand('composeAndroid.debug', debug),
    vscode.debug.registerDebugConfigurationProvider('compose-android', provider),
    vscode.debug.registerDebugAdapterDescriptorFactory('compose-android', { createDebugAdapterDescriptor: () => new vscode.DebugAdapterExecutable(adapter) }),
    // lldb-server ends with the session; this makes sure of it, and of the forwarded ports.
    vscode.debug.onDidTerminateDebugSession(s => { if (s.type === 'compose-android') ask('debug-end').catch(() => {}) }))
  // Phones come and go; look when it matters.
  const timer = setInterval(() => { if (vscode.window.state.focused) refresh() }, 10000)
  context.subscriptions.push(phone, play, vscode.commands.registerCommand('composeAndroid.pick', pick), vscode.commands.registerCommand('composeAndroid.run', run),
    vscode.window.onDidChangeWindowState(s => { if (s.focused) refresh() }), vscode.tasks.onDidEndTask(refresh), { dispose: () => clearInterval(timer) })
  refresh()
}
