import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// macOS-style Mission Control. Four fingers up (config/hypr/input.lua) or the
// global neronmoon:expose.toggle show every open window, on every workspace, as a
// live thumbnail in a grid. Click one to go to it; Esc, a click on empty space or
// four fingers up again close it.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool opened: false
  property var windows: []

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function collect() {
    var list = []
    var all = Hyprland.toplevels ? Hyprland.toplevels.values : []
    for (var i = 0; i < all.length; i++) {
      var t = all[i]
      var ipc = t.lastIpcObject || {}
      if (!t.wayland || !ipc.mapped || ipc.hidden) continue
      if (ipc.workspace && ipc.workspace.id < 0) continue  // special workspaces (scratchpads)
      list.push({
        toplevel: t,
        address: String(t.address || ipc.address || ""),
        title: String(ipc.title || t.title || ""),
        appClass: String(ipc.class || ""),
        aspect: ipc.size && ipc.size[1] > 0 ? ipc.size[0] / ipc.size[1] : 1.6,
        workspace: ipc.workspace ? ipc.workspace.id : 0,
        order: ipc.focusHistoryID !== undefined ? ipc.focusHistoryID : 999
      })
    }
    // Workspace by workspace, as they are laid out; inside one, most recent first.
    list.sort(function(a, b) { return a.workspace - b.workspace || a.order - b.order })
    return list
  }

  function toggle() {
    if (root.opened) { root.dismiss(); return }
    Hyprland.refreshToplevels()
    Qt.callLater(function() {
      root.windows = root.collect()
      root.opened = true
      Qt.callLater(function() { keyCatcher.forceActiveFocus() })
    })
  }

  function dismiss() {
    root.opened = false
  }

  function pick(entry) {
    root.dismiss()
    if (!/^(0x)?[0-9a-fA-F]+$/.test(entry.address)) return
    var address = entry.address.indexOf("0x") === 0 ? entry.address : "0x" + entry.address
    // Same as the Cmd+Tab switcher: focus, raise, and pull the app back if hidden.
    Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/app-focus", address])
  }

  GlobalShortcut {
    appid: "neronmoon"
    name: "expose.toggle"
    description: "Show all open windows (Mission Control)"
    onPressed: root.toggle()
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    color: "transparent"
    WlrLayershell.namespace: "neronmoon-expose"

    Rectangle {
      id: backdrop
      anchors.fill: parent
      color: "#d0000000"
      opacity: root.opened ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
    }

    MouseArea {
      anchors.fill: parent
      onClicked: root.dismiss()
    }

    Item {
      id: keyCatcher
      anchors.fill: parent
      focus: true
      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) { root.dismiss(); event.accepted = true }
      }
    }

    Text {
      anchors.centerIn: parent
      visible: root.windows.length === 0
      textFormat: Text.PlainText
      text: strings.t("empty")
      color: "white"
      font.family: Style.font.family
      font.pixelSize: Style.font.subtitle
    }

    Item {
      id: area
      anchors.fill: parent
      anchors.margins: Math.round(48 * Style.fontScale)
      anchors.topMargin: Math.round(64 * Style.fontScale)

      readonly property int count: root.windows.length
      readonly property int cols: Math.max(1, Math.ceil(Math.sqrt(count * width / Math.max(1, height) / 1.6)))
      readonly property int rows: Math.max(1, Math.ceil(count / cols))
      readonly property real gap: Math.round(28 * Style.fontScale)
      readonly property real labelHeight: Math.round(30 * Style.fontScale)
      readonly property real cellWidth: (width - gap * (cols - 1)) / cols
      readonly property real cellHeight: (height - gap * (rows - 1)) / rows

      opacity: root.opened ? 1 : 0
      scale: root.opened ? 1 : 0.97
      Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
      Behavior on scale { NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

      Repeater {
        model: root.opened ? root.windows : []

        delegate: Item {
          id: cell
          required property var modelData
          required property int index

          readonly property int col: index % area.cols
          readonly property int row: Math.floor(index / area.cols)
          // The last row is centred when it isn't full.
          readonly property int inRow: row === area.rows - 1 ? area.count - row * area.cols : area.cols
          readonly property real rowOffset: (area.cols - inRow) * (area.cellWidth + area.gap) / 2

          x: rowOffset + col * (area.cellWidth + area.gap)
          y: row * (area.cellHeight + area.gap)
          width: area.cellWidth
          height: area.cellHeight

          readonly property real boxHeight: height - area.labelHeight
          readonly property real thumbWidth: Math.min(width, boxHeight * modelData.aspect)
          readonly property real thumbHeight: thumbWidth / modelData.aspect

          Rectangle {
            id: frame
            width: cell.thumbWidth
            height: cell.thumbHeight
            x: (cell.width - width) / 2
            y: (cell.boxHeight - height) / 2
            radius: Math.round(10 * Style.fontScale)
            color: "#30ffffff"
            border.color: hover.containsMouse ? Commons.Color.accent || "#7aa2f7" : "#40ffffff"
            border.width: hover.containsMouse ? 3 : 1
            clip: true

            ScreencopyView {
              anchors.fill: parent
              anchors.margins: frame.border.width
              captureSource: cell.modelData.toplevel.wayland
              live: true
              paintCursor: false
            }
          }

          Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: frame.y + frame.height + Math.round(8 * Style.fontScale)
            width: Math.min(parent.width, frame.width + 40)
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: cell.modelData.title || cell.modelData.appClass
            color: "white"
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          MouseArea {
            id: hover
            x: frame.x
            y: frame.y
            width: frame.width
            height: frame.height
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.pick(cell.modelData)
          }
        }
      }
    }
  }
}
