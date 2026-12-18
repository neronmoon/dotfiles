// The traffic lights of a maximized window. A maximized window has no titlebar
// (hypr/maximized.lua), so the top bar is its header: its close, minimize and
// restore buttons show here, in macOS order and colors, while it is the focused
// window on this bar's monitor. Nothing at all otherwise. Dragging the bar's
// empty space pulls the window out (neronmoon.bar).

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "neronmoon.window-controls"

  readonly property var toplevel: Hyprland.activeToplevel
  // Re-read on every Hyprland event that can change it (see Connections).
  property var ipc: null
  readonly property bool sameMonitor: {
    if (!ipc || !toplevel) return false
    var mon = toplevel.monitor
    var mine = root.QsWindow.window ? Hyprland.monitorFor(root.QsWindow.window.screen) : null
    return !mon || !mine || mon === mine
  }
  readonly property bool shown: !vertical && !!ipc && ipc.fullscreen === 1 && sameMonitor
  readonly property string address: ipc && ipc.address ? String(ipc.address) : ""
  readonly property int dot: 12
  property bool hovered: hover.hovered

  visible: shown
  implicitWidth: shown ? row.implicitWidth + Style.space(16) : 0
  implicitHeight: barSize

  function refresh() {
    root.ipc = root.toplevel ? root.toplevel.lastIpcObject : null
  }

  onToplevelChanged: refresh()
  Component.onCompleted: { Hyprland.refreshToplevels(); refresh() }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var n = event.name
      if (n === "fullscreen" || n === "activewindowv2" || n === "movewindowv2" || n === "closewindow" || n === "focusedmonv2")
        Hyprland.refreshToplevels()
    }
  }
  Connections {
    target: root.toplevel
    ignoreUnknownSignals: true
    function onLastIpcObjectChanged() { root.refresh() }
  }

  function dispatch(what) {
    if (!address) return
    var w = "window = \"address:" + address + "\""
    if (what === "close") Hyprland.dispatch("hl.dsp.window.close({ " + w + " })")
    else if (what === "minimize") Quickshell.execDetached(["omarchy-hyprland-window-minimize", address])
    else if (what === "restore") Hyprland.dispatch("hl.dsp.window.fullscreen({ mode = \"maximized\", action = \"unset\", " + w + " })")
  }

  HoverHandler { id: hover }

  Row {
    id: row
    anchors.verticalCenter: parent.verticalCenter
    anchors.left: parent.left
    anchors.leftMargin: Style.space(8)
    spacing: 8

    Repeater {
      model: [
        { action: "close", color: "#ff5f57", glyph: "×" },
        { action: "minimize", color: "#febc2e", glyph: "−" },
        { action: "restore", color: "#28c840", glyph: "↙" },
      ]
      delegate: Rectangle {
        required property var modelData
        width: root.dot
        height: root.dot
        radius: width / 2
        color: modelData.color
        border.width: 0.5
        border.color: Qt.darker(modelData.color, 1.25)
        opacity: area.pressed ? 0.75 : 1

        Text {
          anchors.centerIn: parent
          anchors.verticalCenterOffset: -0.5
          visible: root.hovered
          text: modelData.glyph
          color: "#66000000"
          font.pixelSize: 10
          font.bold: true
        }

        MouseArea {
          id: area
          anchors.fill: parent
          anchors.margins: -3
          cursorShape: Qt.PointingHandCursor
          onClicked: root.dispatch(modelData.action)
        }
      }
    }
  }
}
