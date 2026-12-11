import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.Commons

// macOS-style screenshot thumbnail. config/bin/mac-screenshot saves the shot to
// /tmp/screenshots and writes "<file>\n<portal path>" to $XDG_RUNTIME_DIR/neronmoon-screenshot;
// the thumbnail then slides in at the bottom right. Drag it into an app to drop the file
// (the portal path, so Flatpak apps like Telegram can read it); leave it and it slides
// away after a few seconds, the file stays in /tmp/screenshots. Hover keeps it; a click
// opens the shot in omasnap's editor.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property string file: ""
  property string dropPath: ""
  property bool shown: false
  property bool dragging: false
  property int serial: 0

  readonly property int thumbWidth: Math.round(220 * Style.fontScale)
  readonly property int margin: Math.round(18 * Style.fontScale)

  function present(text) {
    var lines = String(text || "").split("\n")
    var f = (lines[0] || "").trim()
    var d = (lines[1] || "").trim()
    if (!/^\/tmp\/screenshots\/[^\/]+\.(png|jpg|jpeg)$/i.test(f)) return
    if (d && !/^\/run\/user\/\d+\/doc\/[^\/]+\/[^\/]+$/.test(d)) d = ""
    root.file = f
    root.dropPath = d || f
    root.serial++
    root.shown = true
    hideTimer.restart()
  }

  function dismiss() {
    root.shown = false
    hideTimer.stop()
  }

  FileView {
    id: signal
    path: Quickshell.env("XDG_RUNTIME_DIR") + "/neronmoon-screenshot"
    printErrors: false
    watchChanges: true
    property bool primed: false
    onFileChanged: reload()
    onLoaded: {
      // The first load is whatever an earlier shot left behind: don't show it again.
      if (!primed) { primed = true; return }
      root.present(text())
    }
    onLoadFailed: primed = true
  }

  Timer {
    id: hideTimer
    interval: 5000
    onTriggered: if (!hover.containsMouse && !root.dragging) root.dismiss(); else restart()
  }

  PanelWindow {
    id: win
    visible: root.shown || slide.running
    color: "transparent"
    anchors { right: true; bottom: true }
    margins { right: root.margin; bottom: root.margin }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "neronmoon-screenshot"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    implicitWidth: root.thumbWidth + 8
    implicitHeight: thumb.height + 8

    Item {
      id: card
      width: root.thumbWidth
      height: thumb.height
      y: 4
      x: root.shown ? 4 : win.implicitWidth
      opacity: root.shown ? 1 : 0
      Behavior on x {
        NumberAnimation { id: slide; duration: Style.duration(root.shown ? 220 : 260); easing.type: Easing.OutCubic }
      }
      Behavior on opacity { NumberAnimation { duration: Style.duration(240) } }

      Rectangle {
        anchors.fill: parent
        anchors.margins: -3
        radius: 8
        color: "#20ffffff"
        border.color: "#60ffffff"
        border.width: 1
      }

      Image {
        id: thumb
        width: root.thumbWidth
        height: implicitHeight > 0 ? Math.round(width * implicitHeight / Math.max(1, implicitWidth)) : Math.round(width * 0.62)
        source: root.file ? "file://" + root.file + "?" + root.serial : ""
        sourceSize.width: root.thumbWidth * 2
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        cache: false
        smooth: true
      }

      Item {
        id: dragItem
        width: thumb.width
        height: thumb.height
        Drag.active: dragArea.drag.active
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.proposedAction: Qt.CopyAction
        Drag.mimeData: { "text/uri-list": "file://" + encodeURI(root.dropPath) + "\r\n" }
        Drag.imageSource: thumb.source
        Drag.onDragStarted: root.dragging = true
        Drag.onDragFinished: function(action) {
          root.dragging = false
          dragItem.x = 0
          dragItem.y = 0
          // Dropped or not, it's done, as on macOS; the file stays in /tmp/screenshots.
          root.dismiss()
        }
      }

      MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.OpenHandCursor
      }

      MouseArea {
        id: dragArea
        anchors.fill: parent
        drag.target: dragItem
        drag.threshold: 6
        onClicked: {
          root.dismiss()
          Quickshell.execDetached(["omasnap", "--file", root.file])
        }
      }
    }
  }
}
