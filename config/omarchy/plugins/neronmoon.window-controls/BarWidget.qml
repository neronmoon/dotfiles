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
  // Browsers with their own tab strip keep their own buttons (hypr/maximized.lua).
  readonly property bool browser: !!ipc && (ipc.tags || []).some(function(t) { return String(t).replace(/\*$/, "") === "chromium-based-browser" })
  readonly property bool shown: !vertical && !!ipc && (ipc.tags || []).indexOf("maximized") >= 0 && !browser && sameMonitor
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
      if (n === "fullscreen" || n === "activewindowv2" || n === "movewindowv2" || n === "closewindow" || n === "focusedmonv2" || n === "windowtitlev2" || n === "changefloatingmode") {
        Hyprland.refreshToplevels()
        // The maximized tag lands a moment after the event that caused it (hypr/maximized.lua).
        settle.restart()
      }
    }
  }

  Timer {
    id: settle
    interval: 120
    onTriggered: Hyprland.refreshToplevels()
  }

  // Maximizing sends Hyprland no event of its own (it is a tag and a size), so
  // look again now and then too.
  Timer {
    interval: 1000
    running: true
    repeat: true
    onTriggered: { Hyprland.refreshToplevels(); root.refresh() }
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
    else if (what === "restore") Hyprland.dispatch("(function() nm_max.restore(\"" + address + "\") return hl.dsp.exec_cmd(\"true\") end)()")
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
        { action: "close", color: "#ff5f57", },
        { action: "minimize", color: "#febc2e", },
        { action: "restore", color: "#28c840", },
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

        // Drawn rather than typed, so each sits dead center, as the titlebar's do.
        Canvas {
          anchors.fill: parent
          visible: root.hovered
          onVisibleChanged: requestPaint()
          onWidthChanged: requestPaint()
          onPaint: {
            var c = getContext("2d")
            c.reset()
            c.strokeStyle = "rgba(0, 0, 0, 0.55)"
            c.lineWidth = 1.3
            c.lineCap = "round"
            var a = 3.6, b = width - 3.6, m = width / 2
            c.beginPath()
            if (modelData.action === "close") {
              c.moveTo(a, a); c.lineTo(b, b)
              c.moveTo(b, a); c.lineTo(a, b)
            } else if (modelData.action === "minimize") {
              c.moveTo(a - 0.4, m); c.lineTo(b + 0.4, m)
            } else {
              c.rect(a, a, b - a, b - a)
            }
            c.stroke()
          }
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
