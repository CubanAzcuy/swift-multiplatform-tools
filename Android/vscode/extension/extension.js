// Swift Multiplatform in VS Code: new projects and modules, and where the app runs with Run and Debug in the bottom bar:
// the phone, or the Linux computer when the editor follows Linux.
// The work is done by the swift-multiplatform command and the app's own tasks.
const vscode = require('vscode'), { execFile, spawn } = require('child_process'), fs = require('fs'), path = require('path')

/** swift-multiplatform: from the settings, or written into tool.json by its `editor` command. */
function command() {
  const set = vscode.workspace.getConfiguration('swiftMultiplatform').get('tool')
  if (set) return set
  try { return JSON.parse(fs.readFileSync(path.join(__dirname, 'tool.json'), 'utf8')).tool } catch { return 'swift-multiplatform' }
}
function multiplatform(args, cwd) {
  return new Promise((ok, no) => execFile(command(), args, { cwd, timeout: 60000 }, (e, out, err) =>
    e ? no(new Error(e.code === 'ENOENT' ? 'swift-multiplatform was not found. Run its "editor" command once, or set swiftMultiplatform.tool.' : (err || e.message).replace(/\x1b\[[0-9;]*m/g, '').trim())) : ok(out)))
}
async function newProject() {
  try {
    const name = await vscode.window.showInputBox({ title: 'New Swift Multiplatform Project (1/2)', prompt: 'The name people see', placeHolder: 'My App', ignoreFocusOut: true,
      validateInput: v => /^[A-Za-z]/.test(v.trim()) ? undefined : 'Start with a letter.' })
    if (!name) return
    const folder = name.replace(/[^A-Za-z0-9]/g, '')
    const id = await vscode.window.showInputBox({ title: 'New Swift Multiplatform Project (2/2)', prompt: 'Its id in the stores. It can not be changed after publishing.', value: 'com.example.' + folder.toLowerCase(), ignoreFocusOut: true,
      validateInput: v => /^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$/.test(v) ? undefined : 'Lowercase words with dots, such as com.example.myapp' })
    if (!id) return
    const where = await vscode.window.showOpenDialog({ canSelectFolders: true, canSelectFiles: false, openLabel: `Make ${folder} here`, title: 'Where should the project go?' })
    if (!where) return
    const target = path.join(where[0].fsPath, folder)
    await multiplatform(['new', target, '--name', name.trim(), '--id', id], where[0].fsPath)
    await vscode.commands.executeCommand('vscode.openFolder', vscode.Uri.file(target), { forceNewWindow: !!vscode.workspace.workspaceFolders })
  } catch (e) { vscode.window.showErrorMessage(e.message) }
}
const root = () => vscode.workspace.workspaceFolders?.[0]?.uri.fsPath
async function newModule() {
  try {
    if (!root()) throw new Error('Open the app first.')
    const folder = await vscode.window.showInputBox({ title: 'New Module', prompt: 'Its folder', placeHolder: 'feature/search', validateInput: v => /^[a-z][a-z0-9]*(\/[a-z][a-z0-9]*)*$/.test(v) ? undefined : 'Lowercase, such as feature/search' })
    if (!folder) return
    const own = await vscode.window.showQuickPick(['android', 'apple', 'linux'], { canPickMany: true, title: 'Folders for code of one platform only', placeHolder: 'None: all of it is shared' })
    if (!own) return
    const said = await multiplatform(['module', folder, ...(own.length ? ['--platforms', own.join(',')] : [])], root())
    vscode.window.showInformationMessage(said.replace(/\x1b\[[0-9;]*m/g, '').trim().split('\n').pop().trim())
  } catch (e) { vscode.window.showErrorMessage(e.message) }
}
/** Autocomplete reads Package.swift for one platform at a time. */
async function editorPlatform() {
  const swift = vscode.workspace.getConfiguration('swift'), now = swift.get('swiftEnvironmentVariables') || {}
  const one = await vscode.window.showQuickPick(['android', 'linux', 'apple'].map(p => ({ label: p, description: p === (now.COMPOSE_PLATFORM || 'apple') ? 'now' : '' })), { title: "Which platform's files should autocomplete follow?" })
  if (!one) return
  await swift.update('swiftEnvironmentVariables', { ...now, COMPOSE_PLATFORM: one.label }, vscode.ConfigurationTarget.Workspace)
  if (await vscode.window.showInformationMessage(`Autocomplete follows ${one.label} after a reload.`, 'Reload') === 'Reload') vscode.commands.executeCommand('workbench.action.reloadWindow')
}

let phone
const linux = () => vscode.workspace.getConfiguration('swift').get('swiftEnvironmentVariables')?.COMPOSE_PLATFORM === 'linux'
const platform = () => linux() ? 'linux' : 'android'
async function task(name) { return (await vscode.tasks.fetchTasks()).find(t => t.name === name) }
async function ask(platform, ...args) {
  return new Promise((ok, no) => execFile(command(), [platform, ...args], { timeout: 15000 }, (e, out, err) => e ? no(new Error((err || e.message).replace(/\x1b\[[0-9;]*m/g, '').trim())) : ok(out)))
}
async function list() {
  const on = platform(), lines = (await ask(on, 'devices')).split('\n').filter(Boolean).map(l => l.split('\t'))
  if (on === 'android') return lines.map(([serial, name, picked]) => ({ serial, name, how: wireless(serial), picked: picked === 'picked' }))
  // Hosts for git are no computers to build on.
  return lines.filter(([host]) => !/(^|\.)(github|gitlab|bitbucket)\./.test(host))
    .map(([host, how, picked]) => ({ serial: host, name: how === 'local' ? 'This computer' : host, how, picked: picked === 'picked' }))
}
const wireless = s => /:\d+$|_adb-tls-connect/.test(s) ? 'Wi-Fi' : s.startsWith('emulator-') ? 'emulator' : 'USB'
const icon = () => linux() ? '$(vm) ' : '$(device-mobile) '
let busy = false
async function refresh() {
  if (busy) return
  busy = true
  try {
    const all = await list(), used = all.find(d => d.picked) || (all.length === 1 ? all[0] : undefined)
    const what = linux() ? 'computer' : 'phone'
    phone.text = icon() + (used ? used.name : all.length ? `Pick a ${what}` : `No ${what}`)
    phone.tooltip = used ? `The app runs on ${used.name} (${used.how}). Click for another.` : 'Click to pick where the app runs.'
  } catch (e) { phone.text = icon() + (linux() ? 'No computer' : 'No phone'); phone.tooltip = e.message }
  busy = false
}
async function pick() {
  try {
    const q = list().then(all => {
      if (!all.length) vscode.window.showInformationMessage(linux() ? 'No Linux computer was found. Add one to your ssh config.' : 'No phone or emulator is connected. Turn on USB debugging and plug one in.')
      return all.map(d => ({ label: (d.picked ? '$(check) ' : icon()) + d.name, description: d.how, detail: d.serial, serial: d.serial }))
    })
    const one = await vscode.window.showQuickPick(q, { placeHolder: linux() ? 'Which computer should the app run on?' : 'Which phone should the app run on?' })
    if (!one) return false
    await ask(platform(), 'device', one.serial); await refresh(); return true
  } catch (e) { vscode.window.showErrorMessage(e.message); return false }
}
async function run() {
  const all = await list().catch(() => [])
  if (all.length > 1 && !all.some(d => d.picked) && !await pick()) return
  const name = linux() ? 'Linux: run' : 'Android: run', t = await task(name)
  if (t) await vscode.tasks.executeTask(t); else vscode.window.showErrorMessage(`This folder has no "${name}" task.`)
}
// Building for the debugger takes a while, and what it says belongs in a window.
let output
function prepare(root) {
  output ??= vscode.window.createOutputChannel('Android debugger')
  output.clear()
  return vscode.window.withProgress({ location: vscode.ProgressLocation.Notification, title: 'Building the app for the debugger…', cancellable: true }, (_, cancel) => new Promise((ok, no) => {
    const child = spawn(command(), ['android', 'debug-prep'], { cwd: root })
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
      const all = await list()
      if (all.length > 1 && !all.some(d => d.picked) && !await pick()) return
      await vscode.workspace.saveAll()
      const { adapter: path, ...commands } = await prepare((folder || vscode.workspace.workspaceFolders[0]).uri.fsPath)
      adapter = path
      return { ...debugConfig, ...config, ...commands }
    } catch (e) { vscode.window.showErrorMessage(e.message) }
  }
}
function debug() {
  if (!linux()) return vscode.debug.startDebugging(vscode.workspace.workspaceFolders?.[0], debugConfig)
  // Linux apps are debugged in lldb itself, in a terminal.
  const terminal = vscode.window.createTerminal({ name: 'Linux debugger', cwd: root() })
  terminal.show(); terminal.sendText(`"${command()}" linux debug`)
}
exports.activate = context => {
  context.subscriptions.push(vscode.commands.registerCommand('swiftMultiplatform.new', newProject), vscode.commands.registerCommand('swiftMultiplatform.module', newModule),
    vscode.commands.registerCommand('swiftMultiplatform.platform', editorPlatform))
  if (!root() || !fs.existsSync(path.join(root(), 'compose.properties'))) return      // no app is open: only new projects
  phone = vscode.window.createStatusBarItem('phone', vscode.StatusBarAlignment.Left, 101); phone.name = 'Where the app runs'; phone.command = 'composeAndroid.pick'
  phone.text = '$(device-mobile) …'; phone.show()
  const play = vscode.window.createStatusBarItem('run', vscode.StatusBarAlignment.Left, 100); play.name = 'Run'; play.text = '$(play) Run'; play.tooltip = 'Build and run there'
  play.command = 'composeAndroid.run'; play.show()
  const bug = vscode.window.createStatusBarItem('debug', vscode.StatusBarAlignment.Left, 99); bug.name = 'Debug'; bug.text = '$(debug-alt) Debug'; bug.tooltip = 'Build, start and debug'
  bug.command = 'composeAndroid.debug'; bug.show()
  context.subscriptions.push(bug, vscode.commands.registerCommand('composeAndroid.debug', debug),
    vscode.debug.registerDebugConfigurationProvider('compose-android', provider),
    vscode.debug.registerDebugAdapterDescriptorFactory('compose-android', { createDebugAdapterDescriptor: () => new vscode.DebugAdapterExecutable(adapter) }),
    // lldb-server ends with the session; this makes sure of it, and of the forwarded ports.
    vscode.debug.onDidTerminateDebugSession(s => { if (s.type === 'compose-android') ask('android', 'debug-end').catch(() => {}) }))
  // Phones come and go; look when it matters.
  const timer = setInterval(() => { if (vscode.window.state.focused) refresh() }, 10000)
  context.subscriptions.push(phone, play, vscode.commands.registerCommand('composeAndroid.pick', pick), vscode.commands.registerCommand('composeAndroid.run', run),
    vscode.window.onDidChangeWindowState(s => { if (s.focused) refresh() }),
    vscode.workspace.onDidChangeConfiguration(e => { if (e.affectsConfiguration('swift.swiftEnvironmentVariables')) refresh() }), vscode.tasks.onDidEndTask(refresh), { dispose: () => clearInterval(timer) })
  refresh()
}
