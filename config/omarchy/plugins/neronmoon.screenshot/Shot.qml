import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import qs.Commons

// macOS-style screenshot thumbnail. config/bin/mac-screenshot saves the shot to
// /tmp/screenshots and writes "<file>\n<portal path>" to $XDG_RUNTIME_DIR/neronmoon-screenshot;
// the thumbnail then slides in at the bottom right. Drag it into an app to drop the file
// (the portal path, so Flatpak apps like Telegram can read it); leave it and it slides
// away after a few seconds, the file stays in /tmp/screenshots. Swipe it right (mouse or
// two fingers) to throw the shot away: the file is deleted. Hover keeps it; a click
// pastes the shot into the active window (config/bin/screenshot-paste), a right
// click opens it in omasnap's editor.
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
  // Fixed card height: a tall, narrow shot fits inside the card instead of
  // stretching it up the screen.
  readonly property int thumbHeight: Math.round(thumbWidth * 0.62)
  readonly property int margin: Math.round(18 * Style.fontScale)
  // Room around the card for its shadow; the card itself still sits `margin` from
  // the screen corner.
  readonly property int pad: 28
  readonly property int radius: Math.round(10 * Style.fontScale)

  function present(text) {
    var lines = String(text || "").split("\n")
    var f = (lines[0] || "").trim()
    var d = (lines[1] || "").trim()
    if (!/^\/tmp\/screenshots\/[^\/]+\.(png|jpg|jpeg)$/i.test(f)) return
    if (d && !/^\/run\/user\/\d+\/doc\/[^\/]+\/[^\/]+$/.test(d)) d = ""
    root.file = f
    root.dropPath = d || f
    root.serial++
    card.swipeOffset = 0
    root.shown = true
    hideTimer.restart()
  }

  function dismiss() {
    root.shown = false
    hideTimer.stop()
  }

  // Swiped away: the shot isn't wanted, so delete it and its portal copy.
  function discard() {
    var f = root.file, d = root.dropPath
    // Keep the (now empty) window a moment so the rest of the swipe isn't
    // delivered to the app underneath.
    swallow.restart()
    root.dismiss()
    var cmd = ["sh", "-c", 'rm -f -- "$1"; [ "$2" != "$1" ] && flatpak document-unexport -- "$2" >/dev/null 2>&1; true', "sh", f, d]
    Quickshell.execDetached(cmd)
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
    visible: root.shown || slide.running || swallow.running
    color: "transparent"
    anchors { right: true; bottom: true }
    margins { right: Math.max(0, root.margin - root.pad); bottom: Math.max(0, root.margin - root.pad) }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "neronmoon-screenshot"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    implicitWidth: root.thumbWidth + 2 * root.pad
    implicitHeight: thumb.height + 2 * root.pad

    Item {
      id: card
      width: root.thumbWidth
      height: thumb.height
      y: root.pad
      property real swipeOffset: 0
      // Same feel as the notifications: follows 1:1, decides on release — past
      // half its width or flicked right it goes, otherwise it springs back.
      property real swipeVelocity: 0
      property double swipeLastT: 0
      function track(offset) {
        var now = Date.now(), dt = Math.max(1, now - swipeLastT)
        var v = (offset - swipeOffset) * 1000 / dt
        swipeVelocity = dt > 100 ? v : swipeVelocity * 0.5 + v * 0.5
        swipeLastT = now
        swipeOffset = Math.max(0, offset)
      }
      function release() {
        var flick = Date.now() - swipeLastT < 120 && swipeVelocity > 700 && swipeOffset > 12
        if (swipeOffset > root.thumbWidth / 2 || flick) root.discard()
        else swipeOffset = 0
      }
      x: root.shown ? root.pad + swipeOffset : win.implicitWidth
      // While dragging, the copy under the cursor is the thumbnail; the corner stays empty.
      opacity: root.shown && !root.dragging ? 1 : 0
      Behavior on x {
        enabled: (!dragArea.pressed || dragArea.gesture !== "swipe") && !dragArea.wheelTracking
        NumberAnimation { id: slide; duration: Style.duration(root.shown ? 220 : 260); easing.type: Easing.OutCubic }
      }
      Behavior on opacity { NumberAnimation { duration: Style.duration(240) } }

      // Soft shadow under the card, like macOS's screenshot thumbnail.
      Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: "black"
        layer.enabled: true
        layer.effect: MultiEffect {
          shadowEnabled: true
          shadowColor: "#90000000"
          shadowBlur: 1.0
          shadowVerticalOffset: 6
          blurMax: 24
        }
      }

      // Backdrop for a shot whose shape doesn't fill the card.
      Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: "#e6202020"
      }

      // Rounded-corner mask for the picture.
      Rectangle {
        id: cornerMask
        anchors.fill: parent
        radius: root.radius
        visible: false
        layer.enabled: true
        layer.smooth: true
      }

      Image {
        id: thumb
        width: root.thumbWidth
        height: root.thumbHeight
        source: root.file ? "file://" + root.file + "?" + root.serial : ""
        sourceSize.width: root.thumbWidth * 2
        sourceSize.height: root.thumbHeight * 2
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        cache: false
        smooth: true
        layer.enabled: true
        layer.effect: MultiEffect {
          maskEnabled: true
          maskSource: cornerMask
          maskThresholdMin: 0.5
          maskSpreadAtMin: 1.0
        }
      }

      // Thin edge over the picture.
      Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        border.color: "#40ffffff"
        border.width: 1
      }

      // Drag source: what moves is a small copy of the thumbnail, not the full shot.
      Item {
        id: dragItem
        width: thumb.width
        height: thumb.height
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.proposedAction: Qt.CopyAction
        // A file for apps that take files; the plain path for terminals, where an app
        // like Claude Code turns a pasted image path into an attachment.
        Drag.mimeData: {
          "text/uri-list": "file://" + encodeURI(root.dropPath) + "\r\n",
          "text/plain;charset=utf-8": root.file,
          "text/plain": root.file
        }
        Drag.imageSource: thumb.source
        // Hyprland drops the drag icon's hotspot after the first frame and pins the icon's
        // top-left corner to the cursor (CWLDataDeviceProtocol::renderDND).
        Drag.imageSourceSize: Qt.size(thumb.width, thumb.height)
        Drag.onDragStarted: root.dragging = true
        Drag.onDragFinished: function(action) {
          root.dragging = false
          // No paste on top when the drop comes back as ignored: Ghostty, Telegram and
          // Chromium apps take the drop and still report it ignored, so they got the shot twice.
          dragItem.Drag.active = false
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

      // Press and move: a mostly rightward move is a swipe (the card follows and,
      // past a third of its width, flies off and the shot is deleted); any other
      // move starts dragging the file into an app. A click pastes it into the active
      // window, a right click opens the editor.
      MouseArea {
        id: dragArea
        anchors.fill: parent
        property real startX: 0
        property real startY: 0
        property string gesture: ""
        onPressed: function(mouse) { startX = mouse.x; startY = mouse.y; gesture = "" }
        onPositionChanged: function(mouse) {
          // The area moves with the card: add back how far it has gone.
          var dx = mouse.x + card.swipeOffset - startX, dy = mouse.y - startY
          if (gesture === "") {
            if (Math.abs(dx) < 6 && Math.abs(dy) < 6) return
            gesture = dx > 0 && Math.abs(dx) > Math.abs(dy) * 1.5 ? "swipe" : "drag"
            if (gesture === "drag") dragItem.Drag.active = true
          }
          if (gesture === "swipe") card.track(dx)
        }
        onReleased: {
          if (gesture === "swipe") card.release()
        }
        // Two-finger swipe sideways on the touchpad does the same. In the VM the Mac's
        // trackpad arrives as a plain wheel, so any horizontal scroll counts.
        // As on macOS: the card follows two fingers and nothing goes until they
        // lift; past half its width (or flicked) it flies off, else it slides back.
        // A mouse wheel has no lift, so a few notches sideways are enough there.
        property bool wheelTracking: false
        function wheelRelease() {
          if (!wheelTracking) return
          wheelTracking = false
          card.release()
        }
        onWheel: function(wheel) {
          if (!root.shown) { swallow.restart(); return }
          if (wheel.phase === Qt.ScrollMomentum) return
          if (wheel.phase === Qt.ScrollEnd) { wheelRelease(); return }
          var d = wheel.pixelDelta.x !== 0 ? wheel.pixelDelta.x : wheel.angleDelta.x / 4
          if (d === 0) return
          if (wheel.phase === Qt.NoScrollPhase) {
            card.swipeOffset = card.swipeOffset + Math.abs(d)
            if (card.swipeOffset >= 20) root.discard()
            else swipeReset.restart()
            return
          }
          if (!wheelTracking) { card.swipeVelocity = 0; card.swipeLastT = Date.now() }
          wheelTracking = true
          // Hyprland scales touchpad scroll by scroll_factor 0.4: undo it.
          // Resting fingers send nothing: only the lift (ScrollEnd) decides.
          card.track(card.swipeOffset + d * 2.5)
        }
        // Click: paste the shot into the active window (config/bin/screenshot-paste).
        // Right click: open it in omasnap's editor.
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: function(mouse) {
          if (gesture !== "") return
          root.dismiss()
          if (mouse.button === Qt.RightButton)
            Quickshell.execDetached(["omasnap", "--file", root.file])
          else
            Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/screenshot-paste", root.file])
        }
      }

      Timer { id: swallow; interval: 500 }
      Timer { id: swipeReset; interval: 600; onTriggered: if (root.shown && !dragArea.wheelTracking) card.swipeOffset = 0 }
    }
  }
}
