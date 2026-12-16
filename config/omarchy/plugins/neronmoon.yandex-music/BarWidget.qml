import QtQuick
import Quickshell
import qs.Commons
import qs.Ui
import "file:///home/neronmoon/.config/omarchy/plugins/predmaxim.yandex-music" as YM

// Yandex Music on the bar, always visible while ymd runs: a note, plus
// "Artist — Title" while a track is loaded (pause glyph when paused).
// Left click opens predmaxim.yandex-music's window, right click play/pause,
// middle click next. State comes from ymd's socket through the upstream Link.qml.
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

  visible: music.running
  implicitWidth: visible ? button.implicitWidth : 0
  implicitHeight: button.implicitHeight

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: !root.hasTrack ? "\u{F075A}"
      : (root.music.playing ? "\u{F075A}" : "\u{F03E4}") + " " + root.cut(root.trackText)
    tooltipText: !root.ready ? "Яндекс Музыка: нужен вход"
      : root.hasTrack ? root.trackText + "\nЛКМ — плеер · ПКМ — пауза · СКМ — дальше"
      : "Яндекс Музыка: ничего не играет. Клик — открыть"
    onPressed: function(b) {
      if (b === Qt.RightButton) link.send('{"cmd":"toggle"}\n')
      else if (b === Qt.MiddleButton) link.send('{"cmd":"next"}\n')
      else Quickshell.execDetached(["omarchy-shell", "predmaxim.yandex-music", "toggle"])
    }
  }

  YM.Link { id: link }
}
