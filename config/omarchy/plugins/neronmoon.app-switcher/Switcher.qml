import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "SwitcherModel.js" as SwitcherModel

// Hold Super and press Tab: a row of open apps, most recent first, with the
// previous app picked. More Tabs (Shift+Tab back) walk the row; releasing Super
// switches. A quick tap switches without ever showing the row.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool opened: false
  property bool loaded: false
  property bool revealed: false
  property var apps: []
  property int selectedIndex: 0
  property int pendingSteps: 0

  readonly property int iconSize: Math.round(72 * Style.fontScale)
  readonly property int cellPadding: Style.spacing.md
  readonly property int cellSize: iconSize + cellPadding * 2
  readonly property int maxCells: Math.max(1, Math.floor((panel.width - Style.gapsOut * 4) / cellSize))

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function open(payloadJson) {
    var step = 1
    try { step = JSON.parse(payloadJson || "{}").step || 1 } catch (e) {}
    root.step(step)
  }

  function step(delta) {
    if (!root.opened) {
      root.opened = true
      root.loaded = false
      root.revealed = false
      root.apps = []
      root.pendingSteps = delta
      revealTimer.restart()
      clientsProcess.running = true
      releaseWatcher.running = true
      Qt.callLater(function() { keyCatcher.forceActiveFocus() })
      return
    }
    if (!root.loaded) {
      root.pendingSteps += delta
      return
    }
    root.move(delta)
  }

  function move(delta) {
    var count = root.apps.length
    if (count === 0) return
    root.selectedIndex = ((root.selectedIndex + delta) % count + count) % count
  }

  function load(raw) {
    var clients = []
    try { clients = JSON.parse(raw) } catch (e) {}
    root.apps = SwitcherModel.buildApps(clients)
    root.loaded = true
    root.selectedIndex = 0
    root.move(root.pendingSteps)
    root.pendingSteps = 0
    if (root.commitWhenLoaded) root.commit()
  }

  property bool commitWhenLoaded: false

  function commit() {
    if (!root.opened) return
    if (!root.loaded) {
      root.commitWhenLoaded = true
      return
    }
    var app = root.apps[root.selectedIndex]
    root.dismiss()
    if (app) Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/app-focus", app.address])
  }

  function close() {
    root.opened = false
    root.revealed = false
    root.commitWhenLoaded = false
    revealTimer.stop()
    releaseWatcher.running = false
  }

  function dismiss() {
    root.close()
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "neronmoon.app-switcher")
  }

  // A window's class often isn't its desktop file's name (Vivaldi-flatpak vs
  // com.vivaldi.Vivaldi), so match StartupWMClass first, then let Quickshell guess.
  function entryFor(appClass) {
    var wanted = String(appClass).toLowerCase()
    var apps = DesktopEntries.applications.values
    for (var i = 0; i < apps.length; i++) {
      var sc = apps[i].startupClass
      if (sc && String(sc).toLowerCase() === wanted) return apps[i]
    }
    // Omarchy's terminal windows are the default terminal's (xdg-terminals.list).
    if (wanted === "org.omarchy.terminal" && root.defaultTerminalId.length > 0) {
      var term = DesktopEntries.byId(root.defaultTerminalId)
      if (term) return term
    }
    var guess = DesktopEntries.heuristicLookup(appClass)
    if (guess) return guess
    // Last resort: the class's main word inside a desktop id
    // (Vivaldi-flatpak -> com.vivaldi.Vivaldi).
    var skip = ["flatpak", "desktop", "org", "com", "io", "net", "app", "bin", "stable"]
    var words = wanted.split(/[-_.]+/).filter(function(w) { return w.length > 2 && skip.indexOf(w) < 0 })
    for (var k = 0; k < words.length; k++) {
      for (var j = 0; j < apps.length; j++) {
        if (String(apps[j].id).toLowerCase().split(/[-_.]+/).indexOf(words[k]) >= 0) return apps[j]
      }
    }
    return null
  }

  property string defaultTerminalId: ""
  FileView {
    path: Quickshell.env("HOME") + "/.config/xdg-terminals.list"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      var first = text().split("\n").map(function(l) { return l.trim() }).filter(function(l) { return l.length > 0 && l[0] !== "#" })[0] || ""
      root.defaultTerminalId = first.replace(/\.desktop$/, "")
    }
  }

  function iconFor(appClass) {
    var entry = entryFor(appClass)
    var names = []
    if (entry && entry.icon) names.push(entry.icon)
    names.push(appClass, String(appClass).toLowerCase())
    for (var i = 0; i < names.length; i++) {
      var path = Quickshell.iconPath(names[i], true)
      if (path.length > 0) return path
    }
    return Quickshell.iconPath("application-x-executable", true)
  }

  function nameFor(app) {
    var entry = entryFor(app.appClass)
    return entry && entry.name ? entry.name : SwitcherModel.prettyName(app.appClass)
  }

  function isSuper(key) {
    return key === Qt.Key_Control || key === Qt.Key_Super_L || key === Qt.Key_Super_R || key === Qt.Key_Meta
  }

  GlobalShortcut {
    appid: "neronmoon"
    name: "app-switcher.next"
    description: "App switcher: next app"
    onPressed: root.step(1)
  }

  GlobalShortcut {
    appid: "neronmoon"
    name: "app-switcher.previous"
    description: "App switcher: previous app"
    onPressed: root.step(-1)
  }


  // Switches when Cmd is let go; see app-switcher-wait-release.
  Process {
    id: releaseWatcher
    command: [Quickshell.env("HOME") + "/.local/bin/app-switcher-wait-release"]
    onExited: function(exitCode) { if (exitCode === 0 && root.opened) root.commit() }
  }

  Process {
    id: clientsProcess
    command: ["hyprctl", "clients", "-j"]
    stdout: StdioCollector { onStreamFinished: root.load(text) }
  }

  // A quick Cmd+Tab switches before this fires, so the row never flashes.
  Timer {
    id: revealTimer
    interval: 120
    onTriggered: root.revealed = true
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    WlrLayershell.namespace: "neronmoon-app-switcher"

    MouseArea {
      anchors.fill: parent
      onClicked: root.dismiss()
    }

    Item {
      id: keyCatcher
      anchors.fill: parent
      focus: true

      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) root.dismiss()
        else if (event.key === Qt.Key_Tab) root.step(1)
        else if (event.key === Qt.Key_Backtab) root.step(-1)
        else if (Util.readingKey(event) === Qt.Key_Right) root.step(1)
        else if (Util.readingKey(event) === Qt.Key_Left) root.step(-1)
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.commit()
        else return
        event.accepted = true
      }
      Keys.onReleased: function(event) {
        if (!root.isSuper(event.key)) return
        root.commit()
        event.accepted = true
      }
    }

    BorderSurface {
      id: card
      visible: root.revealed && root.loaded
      anchors.centerIn: parent
      width: row.width + root.cellPadding * 2
      height: row.height + label.height + Style.spacing.md + root.cellPadding * 2
      radius: Style.cornerRadius
      color: Commons.Color.menu.background
      borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Math.max(1, Style.space(2)))
      padding: root.cellPadding

      MouseArea { anchors.fill: parent; onClicked: {} }

      Row {
        id: row
        x: root.cellPadding
        y: root.cellPadding
        visible: root.apps.length > 0

        Repeater {
          model: root.apps.slice(0, root.maxCells)

          delegate: Rectangle {
            id: cell
            required property int index
            required property var modelData

            width: root.cellSize
            height: root.cellSize
            radius: Style.cornerRadius
            color: index === root.selectedIndex ? Commons.Color.menu.selectedBackground : "transparent"

            Image {
              anchors.centerIn: parent
              width: root.iconSize
              height: root.iconSize
              sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
              source: root.iconFor(cell.modelData.appClass)
              smooth: true
              asynchronous: false
            }

            MouseArea {
              anchors.fill: parent
              hoverEnabled: true
              onEntered: root.selectedIndex = cell.index
              onClicked: { root.selectedIndex = cell.index; root.commit() }
            }
          }
        }
      }

      Text {
        id: label
        textFormat: Text.PlainText
        anchors.horizontalCenter: parent.horizontalCenter
        y: (root.apps.length > 0 ? row.y + row.height : root.cellPadding) + Style.spacing.md
        width: Math.max(row.width, Style.space(240))
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: root.apps.length > 0 && root.apps[root.selectedIndex] ? root.nameFor(root.apps[root.selectedIndex]) : strings.t("switcher.empty")
        color: Commons.Color.menu.text
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.title
      }
    }
  }
}
