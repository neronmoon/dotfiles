import QtQuick
import QtQuick.Window
import Quickshell
import qs.Commons
import qs.Ui
import "ym" as YM

// Yandex Music on the bar, always visible while ymd runs: a note, plus
// "Artist — Title" while a track is loaded (pause glyph when paused).
// Left click opens predmaxim.yandex-music's window, right click play/pause,
// middle click next. Glued to the right edge of the MacBook notch: the button is
// parented to the bar window at a fixed x (left edge notchHalf + gap right of
// the middle), so CPU/network widgets changing width can't nudge it. State comes from ymd's socket through the upstream Link.qml.
BarWidget {
  id: root
  moduleName: "neronmoon.yandex-music"

  readonly property int maxChars: 40
  readonly property var music: link.music
  readonly property bool ready: music.running && music.auth === "ok"
  readonly property bool hasTrack: ready && !!music.track

  // WidgetButton's Text format isn't ours to set: strip markup-shaped characters.
  function plain(s) { return String(s || "").replace(/[<>&]/g, "") }
  function cut(s) { return s.length > maxChars ? s.slice(0, maxChars - 1) + "…" : s }

  readonly property string trackText: hasTrack
    ? plain(music.track.artists) + " — " + plain(music.track.title) : ""

  // Half the notch width plus a small gap, logical px at 1728 wide (the 16"
  // panel at scale 2); a wider logical screen (a scaled mode) shrinks the notch
  // in logical px by the same share. Tune if it sits off.
  readonly property real notchHalf: 100 * 1728 / Math.max(1, root.Window.width || 1728)
  // Negative: the button's own side padding already keeps the glyph off the notch.
  readonly property real gap: -6
  readonly property real targetLeft: root.Window.width / 2 + notchHalf + gap

  readonly property bool shown: music.running
  implicitWidth: 0
  implicitHeight: button.implicitHeight

  WidgetButton {
    id: button
    objectName: "neronmoon.yandex-music.button"   // predmaxim Panel.qml hangs its card from this
    parent: root.Window.contentItem
    visible: root.shown
    width: implicitWidth
    height: implicitHeight
    x: root.targetLeft
    y: (parent ? parent.height - height : 0) / 2
    bar: root.bar
    text: root.hasTrack ? root.cut(root.trackText) : "\u{F075A}"
    labelVisible: !root.hasTrack
    fixedWidth: root.hasTrack ? trackRow.implicitWidth + scaledHorizontalMargin * 2 : -1
    tooltipText: !root.ready ? "Яндекс Музыка: нужен вход"
      : root.hasTrack ? root.trackText + "\nЛКМ — плеер · ПКМ — пауза · СКМ — дальше"
      : "Яндекс Музыка: ничего не играет. Клик — открыть"
    onPressed: function(b) {
      if (b === Qt.RightButton) link.send('{"cmd":"toggle"}\n')
      else if (b === Qt.MiddleButton) link.send('{"cmd":"next"}\n')
      else Quickshell.execDetached(["omarchy-shell", "predmaxim.yandex-music", "toggle"])
    }

    Row {
      id: trackRow
      visible: root.hasTrack
      anchors.centerIn: parent
      spacing: Style.space(6)
      scale: button.pressScale

      OpticalGlyph {
        width: Style.bar.iconSize
        height: button.height
        text: root.music.playing ? "\u{F075A}" : "\u{F03E4}"
        fontFamily: button.fontFamily
        fontSize: button.fontSize
        paintedSize: Style.bar.iconSize
        color: button.foreground
      }

      Text {
        id: trackLabel
        textFormat: Text.PlainText
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: (trackMetrics.descent - trackMetrics.ascent + trackMetrics.tightBoundingRect("0").height) / 2
        text: button.text
        color: button.foreground
        font.family: button.fontFamily
        font.pixelSize: button.fontSize
        renderType: Text.NativeRendering

        FontMetrics { id: trackMetrics; font: trackLabel.font }
      }
    }
  }

  YM.Link { id: link }
}
