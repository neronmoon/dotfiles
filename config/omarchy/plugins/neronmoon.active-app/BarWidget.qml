// The focused app's name in bold and its window title beside it, like the app
// name in the macOS menu bar. Fills the free space left of the notch; the right
// section is anchored to the edge, so the clock never moves.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "neronmoon.active-app"

  readonly property var toplevel: ToplevelManager.activeToplevel
  readonly property string appId: toplevel ? String(toplevel.appId || "") : ""
  readonly property string title: toplevel ? String(toplevel.title || "") : ""
  readonly property string appName: {
    if (!appId) return ""
    var entry = entryFor(appId)
    return entry && entry.name ? String(entry.name) : prettyName(appId)
  }
  // A title that only repeats the app's name adds nothing.
  readonly property string detail: title && title.toLowerCase() !== appName.toLowerCase() ? title : ""
  readonly property int maxLabelWidth: Number(setting("maxWidth", 720))
  readonly property color fg: root.bar ? root.bar.barForeground : Commons.Color.foreground

  visible: appName !== "" && !vertical
  implicitWidth: visible ? Math.min(maxLabelWidth, row.implicitWidth) + Style.space(16) : 0
  implicitHeight: barSize

  // A window's class often isn't its desktop file's name (Vivaldi-flatpak vs
  // com.vivaldi.Vivaldi): match StartupWMClass first, then let Quickshell guess.
  function entryFor(appClass) {
    var wanted = String(appClass).toLowerCase()
    var apps = DesktopEntries.applications.values
    for (var i = 0; i < apps.length; i++) {
      var sc = apps[i].startupClass
      if (sc && String(sc).toLowerCase() === wanted) return apps[i]
    }
    if (wanted === "org.omarchy.terminal" && defaultTerminalId.length > 0) {
      var term = DesktopEntries.byId(defaultTerminalId)
      if (term) return term
    }
    var guess = DesktopEntries.heuristicLookup(appClass)
    if (guess) return guess
    var skip = ["flatpak", "desktop", "org", "com", "io", "net", "app", "bin", "stable"]
    var words = wanted.split(/[-_.]+/).filter(function(w) { return w.length > 2 && skip.indexOf(w) < 0 })
    for (var k = 0; k < words.length; k++)
      for (var j = 0; j < apps.length; j++)
        if (String(apps[j].id).toLowerCase().split(/[-_.]+/).indexOf(words[k]) >= 0) return apps[j]
    return null
  }

  function prettyName(appClass) {
    var generic = ["desktop", "app", "application", "client", "gui", "bin"]
    var parts = String(appClass).split(".").filter(function(p) { return p && generic.indexOf(p.toLowerCase()) === -1 })
    var base = parts.length ? parts[parts.length - 1] : String(appClass)
    return base.split(/[-_ ]+/).filter(function(w) { return w }).map(function(w) { return w.charAt(0).toUpperCase() + w.slice(1) }).join(" ")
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

  Item {
    anchors.fill: parent
    anchors.leftMargin: Style.space(8)
    anchors.rightMargin: Style.space(8)
    clip: true

    Row {
      id: row
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(10)

      Text {
        id: nameText
        textFormat: Text.PlainText
        text: root.appName
        color: root.fg
        font.family: root.bar ? root.bar.fontFamily : Style.font.family
        font.pixelSize: Style.font.body
        font.bold: true
      }

      Text {
        textFormat: Text.PlainText
        visible: root.detail !== ""
        width: Math.min(implicitWidth, Math.max(0, root.maxLabelWidth - nameText.implicitWidth - row.spacing))
        text: root.detail
        color: root.fg
        opacity: 0.6
        font.family: root.bar ? root.bar.fontFamily : Style.font.family
        font.pixelSize: Style.font.body
        elide: Text.ElideRight
      }
    }
  }

  MouseArea {
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.NoButton
    onEntered: if (root.bar && root.detail) root.bar.showTooltip(root, root.title)
    onExited: if (root.bar) root.bar.hideTooltip(root)
  }
}
