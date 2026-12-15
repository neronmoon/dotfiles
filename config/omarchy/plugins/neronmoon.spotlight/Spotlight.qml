import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "SpotlightModel.js" as SpotlightModel

// Ctrl+Space: a Raycast-style search field with a list under it. Apps come from
// Omarchy's own app library; a math expression becomes a calculator row, and
// "100 usd" or "100$ в руб" becomes currency rows (open.er-api.com, cached an hour).
// Option+P (or "vault" in the search) opens the Bitwarden vault through the
// local API of bwlite (config/bin/bwlite): copy, details, a full form to add or edit
// an item, sync, lock and delete.
// The card can be dragged anywhere; its place is remembered.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool opened: false
  // search | vault | unlock | details | form | confirm | vpncode
  property string mode: "search"
  property bool vaultDirect: false
  property string query: ""
  property int selectedIndex: 0
  property var results: []
  property var rates: null
  property double ratesAt: 0

  property var vaultItems: []
  property bool vaultLoaded: false
  property var entry: null
  property string formKind: "add"
  property bool showPassword: false
  property var afterUnlock: null
  property bool needCode: false
  property string heldPassword: ""
  property string status: ""
  property bool statusError: false
  property bool busy: false
  // VPN profiles from ~/.local/bin/vpn list, and the one asking for its code.
  readonly property string vpnBin: Quickshell.env("HOME") + "/.local/bin/vpn"
  property var vpnProfiles: []
  property string vpnTarget: ""
  // The last search in the vault: Option+P brings it back (selected), so
  // "ldap", Cmd+Enter (username), then Option+P, Enter (password) works.
  property string vaultQuery: ""

  property real cardX: -1
  property real cardY: -1

  readonly property var appLibrary: shell ? shell.appLibrary : null
  readonly property int cardWidth: Math.min(panel.width - Style.space(80), Style.space(760))
  readonly property int rowHeight: Style.space(44)
  readonly property int bigRowHeight: Style.space(68)
  readonly property int iconSize: Style.space(28)
  readonly property int maxRows: 8
  readonly property string stateFile: Quickshell.env("HOME") + "/.local/state/neronmoon-spotlight.json"
  // When each app was last launched from here: { desktopId: epoch ms }.
  readonly property string recentFile: Quickshell.env("HOME") + "/.local/state/neronmoon-spotlight-recent.json"
  property var recent: ({})

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ---- open / close

  function open() {
    root.vaultDirect = false
    root.show("search")
  }

  function openVault() {
    root.vaultDirect = true
    root.show("vault")
    root.enterVault()
  }

  function show(mode) {
    if (!root.opened) root.toEnglish()
    if (Date.now() - root.ratesAt > 3600 * 1000 && !ratesProcess.running) ratesProcess.running = true
    if (!bindingsProcess.running) bindingsProcess.running = true
    root.loadVpn()
    root.entry = null
    root.status = ""
    root.setMode(mode)
    root.opened = true
  }

  function toggle() {
    if (root.opened && root.mode === "search") root.dismiss()
    else root.open()
  }

  function toggleVault() {
    if (root.opened && root.mode === "vault") root.dismiss()
    else root.openVault()
  }

  function close() {
    if (root.opened) root.restoreLayout()
    root.opened = false
    root.baseItem = null
    fPassword.text = ""
    root.entry = null
    root.afterUnlock = null
    root.needCode = false
    root.heldPassword = ""
    input.text = ""
    secret.text = ""
  }

  function dismiss() {
    root.close()
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "neronmoon.spotlight")
  }

  function setMode(mode) {
    root.mode = mode
    root.showPassword = false
    if (mode === "search" || mode === "vault") {
      var keep = mode === "vault" ? root.vaultQuery : ""
      input.text = keep
      root.query = keep
      root.rebuild()
      Qt.callLater(function() { input.forceActiveFocus(); input.selectAll() })
    } else if (mode === "unlock") {
      secret.text = ""
      Qt.callLater(function() { secret.forceActiveFocus() })
    } else if (mode === "vpncode") {
      vpnCode.text = ""
      Qt.callLater(function() { vpnCode.forceActiveFocus() })
    } else if (mode === "form") {
      Qt.callLater(function() { (root.formKind === "add" ? fName.input : fPassword.input).forceActiveFocus() })
    } else {
      Qt.callLater(function() { keySink.forceActiveFocus() })
    }
  }

  function back() {
    if (root.mode === "search") root.dismiss()
    else if (root.mode === "vault") { if (root.vaultDirect) root.dismiss(); else root.setMode("search") }
    else if (root.mode === "unlock") { root.afterUnlock = null; if (root.vaultDirect) root.dismiss(); else root.setMode("search") }
    else if (root.mode === "vpncode") { root.say("", false); root.setMode("search") }
    else root.setMode("vault")
  }

  function say(text, error) {
    root.status = text
    root.statusError = !!error
  }

  // ---- list

  function rebuild() {
    var rows = []
    var q = root.query.trim()
    if (root.mode === "vault") {
      var items = SpotlightModel.filterVault(root.vaultItems, q, 50)
      for (var v = 0; v < items.length; v++)
        rows.push({ kind: "vault", item: items[v], title: items[v].name, subtitle: items[v].user })
    } else {
      var calc = SpotlightModel.calculate(q)
      if (calc !== null)
        rows.push({ kind: "calc", title: calc, subtitle: q + " =", value: calc })
      var money = SpotlightModel.convert(q, root.rates)
      for (var m = 0; m < money.length; m++)
        rows.push({ kind: "money", title: money[m].title, subtitle: money[m].subtitle, value: money[m].value })
      if (q.length > 0 && /^(va|vau|vaul|vault|pass|пар|пароль|пароли|bit|bitw|bitwarden|rbw)/i.test(q))
        rows.push({ kind: "command", title: strings.t("vault.command"), subtitle: strings.t("vault.commandSub") })
      var vpn = SpotlightModel.matchVpn(root.vpnProfiles, q)
      for (var n = 0; n < vpn.length; n++)
        rows.push({ kind: "vpn", profile: vpn[n],
                    title: (vpn[n].state === "disconnected" ? "Подключить VPN " : "Отключить VPN ") + vpn[n].name,
                    subtitle: vpn[n].state === "connected" ? "подключён" : vpn[n].state === "connecting" ? "подключаюсь…" : "" })
      var system = SpotlightModel.matchCommands(q)
      for (var s = 0; s < system.length; s++)
        rows.push({ kind: "system", command: system[s].command, glyph: system[s].glyph,
                    title: strings.t(system[s].title), subtitle: strings.t(system[s].subtitle) })
      var binds = SpotlightModel.matchBindings(root.bindings, q, 6)
      for (var k = 0; k < binds.length; k++)
        rows.push({ kind: "binding", binding: binds[k], title: binds[k].title, subtitle: "" })
      var apps = root.appLibrary ? root.sortApps(root.appLibrary.sortedEntries(q), q) : []
      var limit = q.length > 0 ? 20 : 8
      for (var i = 0; i < apps.length && i < limit; i++) {
        var e = apps[i].entry
        rows.push({ kind: "app", entry: e, title: root.appLibrary.entryName(e), subtitle: root.appLibrary.entrySubtext(e) || "" })
      }
    }
    root.results = rows
    root.selectedIndex = 0
    list.positionViewAtBeginning()
  }

  function rowH(row) {
    return row && (row.kind === "calc" || row.kind === "money") ? root.bigRowHeight : root.rowHeight
  }

  function listHeight() {
    var h = 0
    for (var i = 0; i < root.results.length && i < root.maxRows; i++) h += root.rowH(root.results[i])
    return Math.max(root.rowHeight, h)
  }

  function move(delta) {
    var count = root.results.length
    if (count === 0) return
    root.selectedIndex = Math.max(0, Math.min(count - 1, root.selectedIndex + delta))
    list.positionViewAtIndex(root.selectedIndex, ListView.Contain)
  }

  function selectedItem() {
    var row = root.results[root.selectedIndex]
    return row && row.kind === "vault" ? row.item : null
  }

  function activate(index) {
    var row = root.results[index]
    if (!row) return
    if (row.kind === "vault") { root.copyField(row.item, "password"); return }
    if (row.kind === "command") { root.setMode("vault"); root.enterVault(); return }
    if (row.kind === "vpn" && row.profile.state === "disconnected") { root.vpnTarget = row.profile.name; root.setMode("vpncode"); return }
    if (row.kind === "vpn") { root.dismiss(); Quickshell.execDetached([root.vpnBin, "down", row.profile.name]); return }
    root.dismiss()
    if (row.kind === "app" && root.appLibrary) { root.noteLaunch(row.entry.id); root.appLibrary.launch(row.entry.id, row.title) }
    else if (row.kind === "system") Quickshell.execDetached(row.command)
    else if (row.kind === "binding") Quickshell.execDetached(SpotlightModel.bindingCommand(row.binding))
    else if (row.kind === "calc" || row.kind === "money") Quickshell.execDetached(["wl-copy", "--", row.value])
  }

  function kindLabel(row) {
    if (row.kind === "app") return strings.t("spotlight.application")
    if (row.kind === "money") return strings.t("spotlight.currency")
    if (row.kind === "command" || row.kind === "system") return strings.t("spotlight.command")
    if (row.kind === "vpn") return "VPN"
    if (row.kind === "binding") return row.binding.keys
    if (row.kind === "vault") return row.item.folder
    return strings.t("spotlight.copy")
  }

  function rowIcon(row) {
    if (row.kind === "app" && root.appLibrary) return root.appLibrary.iconSource(row.entry.icon)
    return ""
  }

  function rowGlyph(row) {
    if (row.kind === "vault" || row.kind === "command") return "󰌋"
    if (row.kind === "calc") return "󰃬"
    if (row.kind === "system") return row.glyph
    if (row.kind === "vpn") return "󰖂"
    if (row.kind === "binding") return "󰌌"
    return ""
  }

  // ---- VPN (config/bin/vpn): the password comes from Bitwarden inside the script,
  // so only the 6-digit code passes through here.

  function loadVpn() {
    root.run([root.vpnBin, "list"], function(ok, out) {
      if (!ok) return
      try { root.vpnProfiles = JSON.parse(out) } catch (e) { return }
      if (root.opened && root.mode === "search") root.rebuild()
    })
  }

  function vpnConnect() {
    var code = vpnCode.text.trim()
    if (!code || root.busy) return
    var name = root.vpnTarget
    root.busy = true
    root.say("Подключаюсь к " + name + "…", false)
    root.run([root.vpnBin, "up", name, code], function(ok, out, err) {
      root.busy = false
      vpnCode.text = ""
      if (ok) {
        root.say("", false)
        root.dismiss()
        Quickshell.execDetached(["notify-send", "-a", "VPN", "VPN " + name + " подключён"])
        return
      }
      var lines = String(err || "").trim().split("\n")
      root.say(lines[lines.length - 1] || "Не удалось подключиться", true)
    })
  }

  // ---- Bitwarden: bwlite on 127.0.0.1:8087 (config/bin/bwlite, bwlite.socket).
  // Logging in uses the bw CLI once per machine; everything after goes through the API.

  readonly property string bwliteBin: Quickshell.env("HOME") + "/.local/bin/bwlite"
  readonly property string authFile: Quickshell.env("HOME") + "/.local/state/bwlite/auth"
  property string authHeader: ""
  readonly property string api: "http://127.0.0.1:8087"
  property var folders: []
  property var baseItem: null
  property int formType: 1
  property bool formFavorite: false
  property bool needLogin: false
  property string email: ""

  FileView {
    path: Quickshell.env("HOME") + "/.config/neronmoon-spotlight/vault.json"
    printErrors: false
    onLoaded: { try { root.email = String(JSON.parse(text()).email || "") } catch (e) {} }
  }

  // bwlite's per-user token; requests without it are refused.
  FileView {
    id: authView
    path: root.authFile
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      var line = String(text() || "").trim()
      root.authHeader = line.indexOf("Authorization: ") === 0 ? line.slice(15) : ""
    }
  }

  Component {
    id: procComponent
    Process {
      id: proc
      property var onDone: null
      property bool ok: false
      property bool finished: false
      stdout: StdioCollector { id: outCollector }
      stderr: StdioCollector { id: errCollector }
      onExited: function(exitCode) { proc.ok = exitCode === 0; settle.start() }
      // The collectors finish a moment after the exit.
      property Timer settle: Timer { interval: 150; onTriggered: proc.finish() }
      function finish() {
        if (proc.finished) return
        proc.finished = true
        var cb = proc.onDone
        var out = outCollector.text
        var err = errCollector.text
        proc.onDone = null
        proc.destroy()
        if (cb) cb(proc.ok, out, err)
      }
    }
  }

  function run(args, done, options) {
    options = options || {}
    var p = procComponent.createObject(root, { command: args, environment: options.env || ({}) })
    p.onDone = done
    p.running = true
  }

  function call(method, path, body, done) {
    var x = new XMLHttpRequest()
    x.onreadystatechange = function() {
      if (x.readyState !== XMLHttpRequest.DONE) return
      if (x.status === 0) done({ ok: false, offline: true, message: "bwlite is not running" })
      else done(SpotlightModel.apiData(x.responseText))
    }
    x.open(method, root.api + path)
    x.setRequestHeader("Authorization", root.authHeader)
    if (body !== undefined) {
      x.setRequestHeader("Content-Type", "application/json")
      x.send(JSON.stringify(body))
    } else {
      x.send()
    }
  }

  function errorText(text) {
    var line = String(text || "").split("\n").filter(function(l) { return l.trim().length > 0 })[0] || "Bitwarden error"
    if (/429|too many/i.test(line)) return strings.t("vault.rateLimited")
    return SpotlightModel.clip(line, 220)
  }

  // bwlite is socket-activated: the first request starts it. Without the token
  // file yet, create it once and try again.
  function whenUnlocked(next) {
    if (!root.authHeader) {
      root.run([root.bwliteBin, "init"], function(ok) {
        if (!ok) { root.say(strings.t("vault.serveDown"), true); return }
        authView.reload()
        initRetry.callback = function() { if (root.authHeader) root.whenUnlocked(next); else root.say(strings.t("vault.serveDown"), true) }
        initRetry.restart()
      })
      return
    }
    root.call("GET", "/status", undefined, function(r) {
      if (!r.ok) { root.say(r.offline ? strings.t("vault.serveDown") : root.errorText(r.message), true); return }
      var status = r.data && r.data.template ? r.data.template.status : ""
      if (status === "unlocked") { next(); return }
      root.needLogin = status === "unauthenticated"
      root.askUnlock(next)
    })
  }

  Timer { id: initRetry; interval: 200; property var callback: null; onTriggered: if (callback) callback() }

  function askUnlock(next) {
    root.afterUnlock = next
    root.say(root.needLogin ? strings.t("vault.loginNeeded").arg(root.email) : "", false)
    root.setMode("unlock")
  }

  function unlock() {
    var typed = secret.text
    if (!typed || root.busy) return
    if (root.needLogin) { root.login(typed); return }
    root.busy = true
    root.say(strings.t("vault.unlocking"), false)
    root.call("POST", "/unlock", { password: typed }, function(r) {
      root.busy = false
      secret.text = ""
      if (!r.ok) { root.say(root.errorText(r.message), true); return }
      root.unlocked()
    })
  }

  function unlocked() {
    root.say("", false)
    var next = root.afterUnlock
    root.afterUnlock = null
    if (next) next()
  }

  // First sign-in on this machine: master password, then the two-step code if the account has one.
  function login(typed) {
    if (!root.email) { root.say(strings.t("vault.noEmail"), true); return }
    var body = root.needCode ? { password: root.heldPassword, code: typed.trim() } : { password: typed }
    root.busy = true
    root.say(strings.t("vault.loggingIn"), false)
    root.call("POST", "/login", body, function(r) {
      root.busy = false
      secret.text = ""
      if (!r.ok) {
        if (r.raw && r.raw.needCode) {
          if (!root.needCode) root.heldPassword = body.password
          root.needCode = true
          root.say(root.needCode && body.code ? root.errorText(r.message) + " · " + strings.t("vault.codeNeeded") : strings.t("vault.codeNeeded"), !!body.code)
          return
        }
        root.needCode = false
        root.heldPassword = ""
        root.say(root.errorText(r.message), true)
        return
      }
      root.needCode = false
      root.needLogin = false
      root.heldPassword = ""
      root.unlocked()
    })
  }

  function enterVault() {
    root.whenUnlocked(function() {
      if (root.mode !== "vault") root.setMode("vault")
      root.loadVault()
    })
  }

  function loadVault() {
    if (!root.vaultLoaded) root.say(strings.t("vault.loading"), false)
    root.call("GET", "/list/object/folders", undefined, function(f) {
      if (f.ok && f.data && Array.isArray(f.data.data)) root.folders = f.data.data
      root.call("GET", "/list/object/items", undefined, function(r) {
        if (!r.ok) { root.say(root.errorText(r.message), true); return }
        root.vaultItems = SpotlightModel.summarize(r.data ? r.data.data : [], root.folders)
        root.vaultLoaded = true
        if (root.status === strings.t("vault.loading")) root.say("", false)
        if (root.mode === "vault") root.rebuild()
      })
    })
  }

  function sync() {
    root.whenUnlocked(function() {
      root.say(strings.t("vault.syncing"), false)
      root.call("POST", "/sync", {}, function(r) {
        if (!r.ok) { root.say(root.errorText(r.message), true); return }
        root.say(strings.t("vault.synced"), false)
        root.loadVault()
      })
    })
  }

  function lockVault() {
    root.call("POST", "/lock", {}, function() {
      root.vaultItems = []
      root.vaultLoaded = false
      root.dismiss()
    })
  }

  // Secrets go straight from the API to the clipboard through a pipe; they never pass through QML.
  function copyField(item, field) {
    if (!item || !SpotlightModel.isId(item.id)) return
    root.whenUnlocked(function() {
      var object = field === "password" ? "password" : field === "username" ? "username" : "totp"
      var cmd = 'curl -sf -H @"$3" "$1/object/' + object + '/$2" | jq -er .data.data | wl-copy -n'
      root.run(["sh", "-c", "set -o pipefail; " + cmd, "sh", root.api, item.id, root.authFile], function(ok, out, err) {
        if (!ok) { root.say(root.errorText(err) || "nothing to copy", true); return }
        root.dismiss()
      })
    })
  }

  function fetchItem(item, next) {
    if (!item || !SpotlightModel.isId(item.id)) return
    root.whenUnlocked(function() {
      root.call("GET", "/object/item/" + item.id, undefined, function(r) {
        if (!r.ok || !r.data) { root.say(root.errorText(r.message), true); return }
        next(r.data)
      })
    })
  }

  function showDetails(item) {
    root.fetchItem(item, function(raw) {
      root.entry = SpotlightModel.itemToForm(raw, root.folders)
      root.say("", false)
      root.setMode("details")
    })
  }

  function openUri(item) {
    if (!item) return
    if (!SpotlightModel.isWebUri(item.uri)) { root.say(strings.t("vault.noUri"), true); return }
    Quickshell.execDetached(["xdg-open", item.uri])
    root.dismiss()
  }

  function fillForm(f) {
    fName.text = f.name; fUser.text = f.user; fPassword.text = f.password; fTotp.text = f.totp
    fUris.text = f.uris.join("\n"); fFolder.text = f.folder; fNotes.text = f.notes; fFields.text = f.fieldsText
    root.formFavorite = f.favorite
  }

  function newItem() {
    root.whenUnlocked(function() {
      root.formKind = "add"
      root.formType = SpotlightModel.TYPE_LOGIN
      root.baseItem = null
      root.entry = null
      root.fillForm({ name: root.mode === "vault" ? root.query.trim() : "", user: "", password: "", totp: "",
                      uris: [], folder: "", notes: "", fieldsText: "", favorite: false })
      root.say("", false)
      root.setMode("form")
    })
  }

  function editItem(item) {
    root.fetchItem(item, function(raw) {
      root.formKind = "edit"
      root.baseItem = raw
      root.formType = raw.type
      root.entry = SpotlightModel.itemToForm(raw, root.folders)
      root.fillForm(root.entry)
      root.say("", false)
      root.setMode("form")
    })
  }

  function generate() {
    root.call("GET", "/generate?length=20&uppercase=true&lowercase=true&number=true&special=true", undefined, function(r) {
      if (!r.ok || !r.data) { root.say(root.errorText(r.message), true); return }
      fPassword.text = String(r.data.data || "")
      root.showPassword = true
    })
  }

  function folderIdFor(name, next) {
    var wanted = name.trim()
    if (!wanted) { next(null); return }
    for (var i = 0; i < root.folders.length; i++) {
      if (root.folders[i].id && String(root.folders[i].name).toLowerCase() === wanted.toLowerCase()) { next(root.folders[i].id); return }
    }
    root.call("POST", "/object/folder", { name: wanted }, function(r) {
      if (!r.ok || !r.data) { root.say(root.errorText(r.message), true); return }
      root.folders = root.folders.concat([r.data])
      next(r.data.id)
    })
  }

  function save() {
    if (root.busy) return
    var name = fName.text.trim()
    if (!name) { root.say(strings.t("vault.nameRequired"), true); return }
    var form = {
      type: root.formType, name: name, user: fUser.text.trim(), password: fPassword.text, totp: fTotp.text.trim(),
      uris: SpotlightModel.splitUris(fUris.text), notes: fNotes.text, fieldsText: fFields.text, favorite: root.formFavorite
    }
    root.busy = true
    root.say(strings.t("vault.saving"), false)
    root.folderIdFor(fFolder.text, function(folderId) {
      var body = SpotlightModel.formToItem(root.baseItem, form, folderId)
      var edit = root.formKind === "edit" && root.baseItem && SpotlightModel.isId(root.baseItem.id)
      root.call(edit ? "PUT" : "POST", edit ? "/object/item/" + root.baseItem.id : "/object/item", body, function(r) {
        root.busy = false
        if (!r.ok) { root.say(root.errorText(r.message), true); return }
        root.baseItem = null
        fPassword.text = ""
        root.setMode("vault")
        root.say(strings.t("vault.saved"), false)
        root.loadVault()
      })
    })
  }

  function askDelete(item) {
    if (!item) return
    root.entry = { id: item.id, name: item.name }
    root.setMode("confirm")
  }

  function confirmDelete() {
    var e = root.entry
    if (!e || !SpotlightModel.isId(e.id)) return
    root.call("DELETE", "/object/item/" + e.id, undefined, function(r) {
      root.setMode("vault")
      if (!r.ok) { root.say(root.errorText(r.message), true); return }
      root.say(strings.t("vault.deleted"), false)
      root.loadVault()
    })
  }

  // ---- keys (physical Cmd arrives as Control; letters by keycode, so any layout works)

  function cmd(event) { return (event.modifiers & Qt.ControlModifier) !== 0 }
  function letter(event) { return SpotlightModel.letterOf(event.nativeScanCode) }
  function isReturn(event) { return event.key === Qt.Key_Return || event.key === Qt.Key_Enter }

  // Shortcuts shared by the vault list and the details view.
  function itemKey(event, item) {
    var L = root.letter(event)
    if (root.isReturn(event)) root.copyField(item, root.cmd(event) ? "username" : "password")
    else if (root.cmd(event) && L === "T") root.copyField(item, "totp")
    else if (root.cmd(event) && L === "O") root.openUri(item)
    else if (root.cmd(event) && L === "E") root.editItem(item)
    else return false
    return true
  }

  function searchKey(event) {
    var L = root.letter(event)
    if (event.key === Qt.Key_Escape) root.back()
    else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) root.move(1)
    else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) root.move(-1)
    else if (event.key === Qt.Key_PageDown) root.move(root.maxRows)
    else if (event.key === Qt.Key_PageUp) root.move(-root.maxRows)
    else if (root.mode === "vault" && event.key === Qt.Key_Backspace && input.text.length === 0 && !root.vaultDirect) root.setMode("search")
    else if (root.mode === "vault" && root.cmd(event) && L === "N") root.newItem()
    else if (root.mode === "vault" && root.cmd(event) && L === "R") root.sync()
    else if (root.mode === "vault" && root.cmd(event) && L === "L") root.lockVault()
    else if (root.mode === "vault" && root.cmd(event) && L === "I") root.showDetails(root.selectedItem())
    else if (root.mode === "vault" && root.cmd(event) && (event.modifiers & Qt.ShiftModifier) && L === "X") root.askDelete(root.selectedItem())
    else if (root.mode === "vault" && root.selectedItem() && root.itemKey(event, root.selectedItem())) {}
    else if (root.isReturn(event)) root.activate(root.selectedIndex)
    else return
    event.accepted = true
  }

  function formKey(event, item) {
    var L = root.letter(event)
    if (event.key === Qt.Key_Escape) root.back()
    else if (item && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
      var next = item.nextItemInFocusChain(event.key === Qt.Key_Tab)
      if (next) next.forceActiveFocus()
    }
    else if (root.cmd(event) && (root.isReturn(event) || L === "S")) root.save()
    else if (root.cmd(event) && L === "G") root.generate()
    else return
    event.accepted = true
  }

  // ---- card position

  FileView {
    id: stateView
    path: root.stateFile
    printErrors: false
    onLoaded: {
      try {
        var s = JSON.parse(text())
        if (typeof s.x === "number" && typeof s.y === "number") { root.cardX = s.x; root.cardY = s.y }
      } catch (e) {}
    }
  }

  // ---- recently used apps

  FileView {
    path: root.recentFile
    printErrors: false
    onLoaded: {
      try { var r = JSON.parse(text()); if (r && typeof r === "object") root.recent = r } catch (e) {}
    }
  }

  function noteLaunch(id) {
    if (!id) return
    var r = {}
    for (var k in root.recent) r[k] = root.recent[k]
    r[id] = Date.now()
    root.recent = r
    Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"', "sh", root.recentFile, JSON.stringify(r)])
  }

  // Most recently used first, then alphabetical (apps never launched from
  // here are equally old). With a query, how well the name matches still
  // comes first: names that start with it, then names that contain it, then
  // the rest (generic name, keywords, initials).
  function sortApps(rows, q) {
    function tier(s) { return !q ? 0 : s >= 9000 ? 0 : s >= 7000 ? 1 : 2 }
    var recent = root.recent
    return rows.slice().sort(function(a, b) {
      return (tier(a.score) - tier(b.score))
        || ((recent[b.entry.id] || 0) - (recent[a.entry.id] || 0))
        || a.name.localeCompare(b.name)
    })
  }

  function savePosition() {
    root.cardX = card.x
    root.cardY = card.y
    Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"', "sh", root.stateFile,
                             JSON.stringify({ x: Math.round(card.x), y: Math.round(card.y) })])
  }

  function clampX(x) { return Math.max(0, Math.min(panel.width - card.width, x)) }
  function clampY(y) { return Math.max(0, Math.min(panel.height - card.height, y)) }

  // ---- shortcuts and rates

  GlobalShortcut {
    appid: "neronmoon"
    name: "spotlight.toggle"
    description: "Spotlight: search apps"
    onPressed: root.toggle()
  }

  GlobalShortcut {
    appid: "neronmoon"
    name: "spotlight.vault"
    description: "Spotlight: search the Bitwarden vault"
    onPressed: root.toggleVault()
  }

  // Typing here starts in English: on open the layout goes to the first one (us),
  // and on close it goes back to the one that was on before.
  property int prevLayout: -1
  function toEnglish() {
    root.prevLayout = -1
    if (!layoutProcess.running) layoutProcess.running = true
  }
  function restoreLayout() {
    if (root.prevLayout > 0) Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", String(root.prevLayout)])
    root.prevLayout = -1
  }
  Process {
    id: layoutProcess
    command: ["sh", "-c", "i=$(hyprctl devices -j | jq '[.keyboards[] | select(.main)][0].active_layout_index // 0'); echo \"$i\"; [ \"$i\" = 0 ] || hyprctl switchxkblayout all 0 >/dev/null"]
    stdout: StdioCollector {
      onStreamFinished: {
        var i = parseInt(text, 10)
        if (root.opened && i > 0) root.prevLayout = i
      }
    }
  }

  // Omarchy's keybindings (the old Ctrl+K list), re-read on every open: 0.1 s.
  property var bindings: []
  Process {
    id: bindingsProcess
    command: ["omarchy-menu-keybindings", "--records"]
    stdout: StdioCollector {
      onStreamFinished: {
        root.bindings = SpotlightModel.parseBindings(text)
        if (root.opened && root.mode === "search") root.rebuild()
      }
    }
  }

  Process {
    id: ratesProcess
    command: ["curl", "-sf", "--max-time", "8", "--max-filesize", "200000", "https://open.er-api.com/v6/latest/USD"]
    stdout: StdioCollector {
      onStreamFinished: {
        var parsed = SpotlightModel.parseRates(text)
        if (!parsed) return
        root.rates = parsed
        root.ratesAt = Date.now()
        if (root.opened && root.mode === "search") root.rebuild()
      }
    }
  }

  Connections {
    target: root.appLibrary
    function onAppsChanged() { if (root.opened && root.mode === "search") root.rebuild() }
  }

  // ---- UI

  component Label: Text {
    textFormat: Text.PlainText
    color: Commons.Color.menu.text
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.body
    elide: Text.ElideRight
  }

  component Field: Item {
    id: field
    property string label: ""
    property alias text: fieldInput.text
    property alias input: fieldInput
    property bool readOnly: false
    property bool secret: false
    width: parent ? parent.width : 0
    height: Style.space(34)

    Label {
      id: fieldLabel
      width: Style.space(120)
      anchors.verticalCenter: parent.verticalCenter
      text: field.label
      opacity: 0.6
    }

    Rectangle {
      anchors.left: fieldLabel.right
      anchors.right: parent.right
      height: parent.height
      radius: Style.cornerRadius
      color: Commons.Color.menu.selectedBackground
      opacity: field.readOnly ? 0.45 : 1
      border.width: fieldInput.activeFocus ? 1 : 0
      border.color: Commons.Color.accent

      TextInput {
        id: fieldInput
        anchors.fill: parent
        anchors.leftMargin: Style.space(10)
        anchors.rightMargin: Style.space(10)
        verticalAlignment: TextInput.AlignVCenter
        readOnly: field.readOnly
        activeFocusOnTab: !field.readOnly
        echoMode: field.secret && !root.showPassword ? TextInput.Password : TextInput.Normal
        color: Commons.Color.menu.text
        selectionColor: Commons.Color.accent
        selectByMouse: true
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.body
        clip: true
        Keys.onPressed: function(event) { root.formKey(event, fieldInput) }
      }
    }
  }

  component Area: Row {
    id: area
    property string label: ""
    property alias text: areaEdit.text
    property alias input: areaEdit
    property int boxHeight: Style.space(64)
    width: parent ? parent.width : 0

    Label { width: Style.space(120); text: area.label; opacity: 0.6 }
    Rectangle {
      width: area.width - Style.space(120)
      height: area.boxHeight
      radius: Style.cornerRadius
      color: Commons.Color.menu.selectedBackground
      border.width: areaEdit.activeFocus ? 1 : 0
      border.color: Commons.Color.accent
      Flickable {
        id: areaFlick
        anchors.fill: parent
        anchors.margins: Style.space(8)
        contentHeight: areaEdit.contentHeight
        clip: true
        TextEdit {
          id: areaEdit
          width: areaFlick.width
          textFormat: TextEdit.PlainText
          wrapMode: TextEdit.Wrap
          activeFocusOnTab: true
          selectByMouse: true
          color: Commons.Color.menu.text
          selectionColor: Commons.Color.accent
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.body
          Keys.onPressed: function(event) { root.formKey(event, areaEdit) }
        }
      }
    }
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    WlrLayershell.namespace: "neronmoon-spotlight"

    MouseArea {
      anchors.fill: parent
      onClicked: root.dismiss()
    }

    BorderSurface {
      id: card
      x: root.cardX >= 0 ? root.clampX(root.cardX) : Math.round((panel.width - width) / 2)
      y: root.cardY >= 0 ? root.clampY(root.cardY) : Math.round(panel.height * 0.22)
      width: root.cardWidth
      height: header.height + divider.height + body.height + footer.height
      radius: Style.cornerRadius
      color: Commons.Color.menu.background
      borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Math.max(1, Style.space(2)))

      MouseArea { anchors.fill: parent; onClicked: {} }

      // Drag the card by any empty spot: the header, the footer, the margins.
      DragHandler {
        id: dragger
        target: card
        grabPermissions: PointerHandler.CanTakeOverFromAnything
        xAxis.minimum: 0
        xAxis.maximum: panel.width - card.width
        yAxis.minimum: 0
        yAxis.maximum: panel.height - card.height
        onActiveChanged: if (!active) root.savePosition()
      }

      Item {
        id: keySink
        focus: true
        Keys.onPressed: function(event) {
          if (root.mode === "confirm") {
            if (root.isReturn(event)) root.confirmDelete()
            else if (event.key === Qt.Key_Escape) root.setMode("vault")
            else return
            event.accepted = true
          } else if (root.mode === "details") {
            if (event.key === Qt.Key_Escape) root.back()
            else if (root.entry && root.itemKey(event, root.entry)) {}
            else return
            event.accepted = true
          }
        }
      }

      Item {
        id: header
        width: parent.width
        height: Style.space(56)

        TextInput {
          id: input
          visible: root.mode === "search" || root.mode === "vault"
          anchors.fill: parent
          anchors.leftMargin: Style.space(20)
          anchors.rightMargin: Style.space(20)
          verticalAlignment: TextInput.AlignVCenter
          color: Commons.Color.menu.text
          selectionColor: Commons.Color.accent
          selectByMouse: false
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.title
          clip: true
          onTextChanged: {
            root.query = text
            // Only what is typed: close() empties the field, and that must not forget the query.
            if (root.opened && root.mode === "vault") root.vaultQuery = text
            root.rebuild()
          }
          Keys.onPressed: function(event) { root.searchKey(event) }

          Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text.length === 0
            text: root.mode === "vault" ? strings.t("vault.placeholder") : strings.t("spotlight.placeholder")
            opacity: 0.45
            font: input.font
          }
        }

        TextInput {
          id: secret
          visible: root.mode === "unlock"
          anchors.fill: parent
          anchors.leftMargin: Style.space(20)
          anchors.rightMargin: Style.space(20)
          verticalAlignment: TextInput.AlignVCenter
          echoMode: root.needCode ? TextInput.Normal : TextInput.Password
          color: Commons.Color.menu.text
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.title
          clip: true
          Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) root.back()
            else if (root.isReturn(event)) root.unlock()
            else return
            event.accepted = true
          }

          Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: secret.text.length === 0
            text: root.needCode ? "󰦯  " + strings.t("vault.codePlaceholder") : "󰌾  " + strings.t("vault.unlockPlaceholder")
            opacity: 0.45
            font: secret.font
          }
        }

        TextInput {
          id: vpnCode
          visible: root.mode === "vpncode"
          anchors.fill: parent
          anchors.leftMargin: Style.space(20)
          anchors.rightMargin: Style.space(20)
          verticalAlignment: TextInput.AlignVCenter
          echoMode: TextInput.Password
          color: Commons.Color.menu.text
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.title
          enabled: !root.busy
          clip: true
          Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) root.back()
            else if (root.isReturn(event)) root.vpnConnect()
            else return
            event.accepted = true
          }

          Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: vpnCode.text.length === 0
            text: "󰖂  " + root.vpnTarget + ": код из аутентификатора"
            opacity: 0.45
            font: vpnCode.font
          }
        }

        Label {
          visible: root.mode === "details" || root.mode === "form" || root.mode === "confirm"
          anchors.fill: parent
          anchors.leftMargin: Style.space(20)
          anchors.rightMargin: Style.space(20)
          verticalAlignment: Text.AlignVCenter
          font.pixelSize: Style.font.title
          font.bold: true
          text: root.mode === "form"
            ? (root.formKind === "add" ? strings.t("vault.newTitle") : strings.t("vault.editTitle").arg(root.entry ? root.entry.name : ""))
            : (root.entry ? "󰌋  " + root.entry.name : "")
        }
      }

      Rectangle {
        id: divider
        anchors.top: header.bottom
        width: parent.width
        height: 1
        color: Commons.Color.menu.border
        opacity: 0.5
      }

      Item {
        id: body
        anchors.top: divider.bottom
        width: parent.width
        height: root.mode === "search" || root.mode === "vault" ? listBox.height
              : root.mode === "details" ? details.height + Style.space(24)
              : root.mode === "form" ? form.height + Style.space(24)
              : root.mode === "confirm" ? Style.space(56) : 0

        Item {
          id: listBox
          visible: root.mode === "search" || root.mode === "vault"
          width: parent.width
          height: root.listHeight() + Style.space(12)

          Label {
            anchors.centerIn: parent
            visible: root.results.length === 0
            text: root.mode === "vault" && !root.vaultLoaded ? strings.t("vault.loading") : strings.t("spotlight.empty")
            opacity: 0.5
          }

          ListView {
            id: list
            anchors.fill: parent
            anchors.margins: Style.space(6)
            clip: true
            interactive: root.results.length > root.maxRows
            boundsBehavior: Flickable.StopAtBounds
            model: root.results

            delegate: Rectangle {
              id: rowItem
              required property int index
              required property var modelData

              readonly property bool big: modelData.kind === "calc" || modelData.kind === "money"
              width: list.width
              height: root.rowH(modelData)
              radius: Style.cornerRadius
              color: index === root.selectedIndex ? Commons.Color.menu.selectedBackground : "transparent"

              Image {
                id: icon
                anchors.left: parent.left
                anchors.leftMargin: Style.space(12)
                anchors.verticalCenter: parent.verticalCenter
                width: root.iconSize
                height: root.iconSize
                sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
                source: root.rowIcon(rowItem.modelData)
                visible: source.toString().length > 0
                smooth: true
              }

              Label {
                anchors.centerIn: icon
                visible: !icon.visible
                text: root.rowGlyph(rowItem.modelData)
                color: Commons.Color.accent
                font.pixelSize: Math.round(root.iconSize * 0.8)
              }

              Label {
                id: title
                anchors.left: icon.right
                anchors.leftMargin: Style.space(12)
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, parent.width * 0.6)
                text: rowItem.modelData.title
                font.bold: rowItem.big
                font.pixelSize: rowItem.big ? Math.round(Style.font.title * 1.6) : Style.font.body
              }

              Label {
                anchors.left: title.right
                anchors.leftMargin: Style.space(10)
                anchors.right: kind.left
                anchors.rightMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                text: rowItem.modelData.subtitle
                opacity: 0.5
                font.pixelSize: Style.font.bodySmall
              }

              Label {
                id: kind
                anchors.right: parent.right
                anchors.rightMargin: Style.space(14)
                anchors.verticalCenter: parent.verticalCenter
                text: root.kindLabel(rowItem.modelData)
                opacity: 0.45
                font.pixelSize: Style.font.bodySmall
              }

              MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onEntered: root.selectedIndex = rowItem.index
                onClicked: root.activate(rowItem.index)
              }
            }
          }
        }

        Column {
          id: details
          visible: root.mode === "details"
          x: Style.space(20)
          y: Style.space(12)
          width: parent.width - Style.space(40)
          spacing: Style.space(8)

          Repeater {
            model: root.entry && root.mode === "details" ? [
              [strings.t("vault.username"), root.entry.user],
              [strings.t("vault.password"), root.showPassword ? root.entry.password : "••••••••••••"],
              [strings.t("vault.totp"), root.entry.hasTotp ? "⌘T" : ""],
              [strings.t("vault.uris"), root.entry.uris.join("  ")],
              [strings.t("vault.folder"), root.entry.folder],
              [strings.t("vault.fields"), root.entry.fieldsText.split("
").map(function(l) { return l.replace(/:.*/, ": •••") }).join("  ")]
            ].filter(function(r) { return r[1] }) : []

            delegate: Row {
              required property var modelData
              width: details.width
              Label { width: Style.space(160); text: modelData[0]; opacity: 0.6 }
              Label { width: details.width - Style.space(160); text: modelData[1] }
            }
          }

          Label {
            visible: !!(root.entry && root.entry.notes)
            width: details.width
            text: root.entry ? root.entry.notes : ""
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            maximumLineCount: 12
            opacity: 0.8
          }
        }

        Column {
          id: form
          visible: root.mode === "form"
          x: Style.space(20)
          y: Style.space(12)
          width: parent.width - Style.space(40)
          spacing: Style.space(8)

          Row {
            spacing: Style.space(6)
            visible: root.formKind === "add"
            Button {
              text: strings.t("vault.typeLogin")
              active: root.formType === 1
              onClicked: root.formType = 1
            }
            Button {
              text: strings.t("vault.typeNote")
              active: root.formType === 2
              onClicked: root.formType = 2
            }
          }

          Field { id: fName; label: strings.t("vault.name") }
          Field { id: fUser; label: strings.t("vault.username"); visible: root.formType === 1 }

          Item {
            width: form.width
            height: fPassword.height
            visible: root.formType === 1
            Field { id: fPassword; label: strings.t("vault.password"); secret: true; width: parent.width - pwButtons.width - Style.space(8) }
            Row {
              id: pwButtons
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(6)
              Button {
                text: root.showPassword ? strings.t("vault.hide") : strings.t("vault.show")
                onClicked: root.showPassword = !root.showPassword
              }
              Button {
                text: strings.t("vault.generate") + " ⌘G"
                onClicked: root.generate()
              }
            }
          }

          Field { id: fTotp; label: strings.t("vault.totpKey"); secret: true; visible: root.formType === 1 }
          Area { id: fUris; label: strings.t("vault.uris"); boxHeight: Style.space(52); visible: root.formType === 1 }
          Field { id: fFolder; label: strings.t("vault.folder") }
          Area { id: fNotes; label: strings.t("vault.notes"); boxHeight: Style.space(80) }
          Area { id: fFields; label: strings.t("vault.fields"); boxHeight: Style.space(52) }

          Item {
            width: form.width
            height: saveButton.height
            Button {
              anchors.left: parent.left
              anchors.leftMargin: Style.space(120)
              text: (root.formFavorite ? "★ " : "☆ ") + strings.t("vault.favorite")
              active: root.formFavorite
              onClicked: root.formFavorite = !root.formFavorite
            }
            Button {
              id: saveButton
              anchors.right: parent.right
              text: strings.t("vault.save") + " ⌘↵"
              onClicked: root.save()
            }
          }
        }

        Label {
          visible: root.mode === "confirm"
          anchors.centerIn: parent
          text: strings.t("vault.confirmDelete").arg(root.entry ? root.entry.name : "")
          color: Commons.Color.menu.text
        }
      }

      Item {
        id: footer
        anchors.top: body.bottom
        width: parent.width
        height: root.mode === "search" && !root.status ? 0 : Style.space(32)
        visible: height > 0

        Rectangle { width: parent.width; height: 1; color: Commons.Color.menu.border; opacity: 0.5 }

        Label {
          anchors.left: parent.left
          anchors.leftMargin: Style.space(16)
          anchors.right: parent.right
          anchors.rightMargin: Style.space(16)
          anchors.verticalCenter: parent.verticalCenter
          font.pixelSize: Style.font.bodySmall
          color: root.statusError ? Commons.Color.urgent : Commons.Color.menu.text
          opacity: root.status ? 0.9 : 0.5
          text: root.status ? root.status
              : root.mode === "vault" ? strings.t("vault.hintsList")
              : root.mode === "details" ? strings.t("vault.hintsDetails")
              : root.mode === "form" ? strings.t("vault.hintsForm")
              : root.mode === "unlock" ? strings.t("vault.hintsUnlock")
              : root.mode === "vpncode" ? "Enter — подключить · Esc — назад"
              : ""
        }
      }
    }
  }
}
