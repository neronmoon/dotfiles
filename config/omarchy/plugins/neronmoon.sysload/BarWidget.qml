// CPU load and network traffic, left of the notch. One small bash loop reads
// /proc every 2 seconds and prints "cpu% rx-bytes/s tx-bytes/s". Click opens btop.

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "neronmoon.sysload"

  property int cpu: 0
  property real rx: 0
  property real tx: 0
  // Nothing follows this widget in its section, so numbers can take their own
  // width; set fixedSlots to true to reserve room for the widest value instead.
  readonly property bool fixedSlots: Boolean(setting("fixedSlots", false))
  readonly property color fg: root.bar ? root.bar.barForeground : Commons.Color.foreground

  visible: !vertical
  implicitWidth: visible ? row.implicitWidth + Style.space(16) : 0
  implicitHeight: barSize

  // VPN tunnels carry the same bytes as the real interface: count real ones only.
  readonly property string sampler: '
    read_all() {
      read -r _ a b c d e f g h _ < /proc/stat
      idle=$((d + e)); total=$((a + b + c + d + e + f + g + h))
      rx=0; tx=0
      while read -r line; do
        name=${line%%:*}; name=${name// /}
        case $name in lo|tun*|wg*|tap*|docker*|veth*|br-*|virbr*|Inter-*|face*) continue ;; esac
        set -- ${line#*:}
        rx=$((rx + $1)); tx=$((tx + $9))
      done < /proc/net/dev
    }
    read_all; pi=$idle pt=$total pr=$rx px=$tx
    while sleep 2; do
      read_all
      dt=$((total - pt)); cpu=0
      [ $dt -gt 0 ] && cpu=$(( (100 * (dt - (idle - pi))) / dt ))
      echo "$cpu $(( (rx - pr) / 2 )) $(( (tx - px) / 2 ))"
      pi=$idle pt=$total pr=$rx px=$tx
    done'

  Process {
    running: root.visible
    command: ["bash", "-c", root.sampler]
    stdout: SplitParser {
      onRead: function(line) {
        var p = String(line).trim().split(/\s+/)
        if (p.length !== 3) return
        root.cpu = Math.max(0, Math.min(100, Number(p[0]) || 0))
        root.rx = Math.max(0, Number(p[1]) || 0)
        root.tx = Math.max(0, Number(p[2]) || 0)
      }
    }
  }

  // Compact, per second: 0K … 999K, then 1.2M.
  function rate(bytes) {
    if (bytes < 1000 * 1024) return Math.round(bytes / 1024) + "K"
    return (bytes / 1024 / 1024).toFixed(1) + "M"
  }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: Style.space(10)

    Row {
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(4)
      Text {
        textFormat: Text.PlainText
        anchors.verticalCenter: parent.verticalCenter
        text: "\u{F0EE0}"
        color: root.fg
        font.family: root.bar ? root.bar.fontFamily : Style.font.family
        font.pixelSize: Style.font.icon
      }
      Slot { text: root.cpu + "%"; widest: "100%"; alignRight: false }
    }

    // With fixed slots, download's slack goes in front of it and upload's after
    // it, so the pair stays tight either way.
    Row {
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(6)
      Slot { text: "↓" + root.rate(root.rx); widest: "↓999K"; alignRight: true }
      Slot { text: "↑" + root.rate(root.tx); widest: "↑999K"; alignRight: false }
    }
  }

  // A number, optionally in a fixed-width slot (see fixedSlots).
  component Slot: Item {
    property alias text: value.text
    property alias widest: probe.text
    property bool alignRight: false
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    width: root.fixedSlots ? probe.implicitWidth : value.implicitWidth
    height: value.implicitHeight
    Text {
      id: probe
      visible: false
      textFormat: Text.PlainText
      font: value.font
    }
    Text {
      id: value
      textFormat: Text.PlainText
      anchors.right: parent.alignRight ? parent.right : undefined
      anchors.left: parent.alignRight ? undefined : parent.left
      color: root.fg
      font.family: root.bar ? root.bar.fontFamily : Style.font.family
      font.pixelSize: Style.font.body
      font.features: { "tnum": 1 }
    }
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: Quickshell.execDetached(["omarchy-launch-or-focus-tui", "btop"])
  }
}
