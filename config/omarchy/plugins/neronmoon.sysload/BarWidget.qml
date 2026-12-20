// CPU load, memory in use and network traffic, left of the notch. One small bash loop reads
// /proc every 2 seconds and prints "cpu% rx-bytes/s tx-bytes/s mem-used-kB mem-total-kB".
// Temperatures ride along: the hottest CPU core and the hottest GPU sensor, in °C.
// Click opens a mini monitor: graphs of the last two minutes and the top five apps,
// sorted by CPU or memory by clicking the column header (config/bin/sysload-top,
// which runs only while it is open).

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
  property real memUsed: 0
  property real memTotal: 0
  property int cpuTemp: 0
  property int gpuTemp: 0
  // The last two minutes, one point per sample, kept even while the popup is closed.
  readonly property int historySize: 60
  property var cpuHistory: []
  property var memHistory: []
  property var rxHistory: []
  property var txHistory: []
  property var cpuTempHistory: []
  property var gpuTempHistory: []
  property var apps: []
  // "cpu" or "mem": the column the top apps are sorted by.
  property string sortBy: "cpu"
  readonly property var sortedApps: {
    var key = root.sortBy, other = key === "cpu" ? "mem" : "cpu"
    return root.apps.slice().sort(function(a, b) {
      return (Number(b[key]) - Number(a[key])) || (Number(b[other]) - Number(a[other]))
    }).slice(0, 5)
  }
  property bool popupOpen: false
  function close() { popupOpen = false }

  function pushed(list, value) {
    var next = list.slice(Math.max(0, list.length - historySize + 1))
    next.push(value)
    return next
  }
  // Nothing follows this widget in its section, so numbers can take their own
  // width; set fixedSlots to true to reserve room for the widest value instead.
  readonly property bool fixedSlots: Boolean(setting("fixedSlots", false))
  readonly property color fg: root.bar ? root.bar.barForeground : Commons.Color.foreground

  visible: !vertical
  implicitWidth: visible ? row.implicitWidth + Style.space(16) : 0
  // Open-popup mark under the whole widget (CPU, memory and network), not the bar's
  // default 55% of the slot, which sat under the memory reading only.
  readonly property real openPanelIndicatorWidth: row.implicitWidth
  implicitHeight: barSize

  // VPN tunnels carry the same bytes as the real interface: count real ones only.
  // Temperatures: CPU from the cpu-* thermal zones, GPU from hwmon sensors labelled
  // GPU (Apple SMC); 0 when the machine has none.
  readonly property string sampler: '
    cz=(); for z in /sys/class/thermal/thermal_zone*; do
      read -r ty < "$z/type" 2>/dev/null; case $ty in cpu-*|x86_pkg_temp|*cpu*) cz+=("$z/temp") ;; esac
    done
    gz=(); for l in /sys/class/hwmon/hwmon*/temp*_label; do
      read -r lb < "$l" 2>/dev/null; case $lb in GPU*) gz+=("${l%_label}_input") ;; esac
    done
    maxof() { m=0; for f in "$@"; do read -r v < "$f" 2>/dev/null || continue; [ "$v" -gt "$m" ] && m=$v; done; }
    read_all() {
      maxof "${cz[@]}"; ct=$((m / 1000)); maxof "${gz[@]}"; gt=$((m / 1000))
      read -r _ a b c d e f g h _ < /proc/stat
      idle=$((d + e)); total=$((a + b + c + d + e + f + g + h))
      rx=0; tx=0
      while read -r line; do
        name=${line%%:*}; name=${name// /}
        case $name in lo|tun*|wg*|tap*|docker*|veth*|br-*|virbr*|Inter-*|face*) continue ;; esac
        set -- ${line#*:}
        rx=$((rx + $1)); tx=$((tx + $9))
      done < /proc/net/dev
      while read -r key value _; do
        case $key in MemTotal:) mt=$value ;; MemAvailable:) ma=$value ;; esac
      done < /proc/meminfo
    }
    read_all; pi=$idle pt=$total pr=$rx px=$tx
    while sleep 2; do
      read_all
      dt=$((total - pt)); cpu=0
      [ $dt -gt 0 ] && cpu=$(( (100 * (dt - (idle - pi))) / dt ))
      echo "$cpu $(( (rx - pr) / 2 )) $(( (tx - px) / 2 )) $((mt - ma)) $mt $ct $gt"
      pi=$idle pt=$total pr=$rx px=$tx
    done'

  Process {
    running: root.visible
    command: ["bash", "-c", root.sampler]
    stdout: SplitParser {
      onRead: function(line) {
        var p = String(line).trim().split(/\s+/)
        if (p.length !== 7) return
        root.cpu = Math.max(0, Math.min(100, Number(p[0]) || 0))
        root.rx = Math.max(0, Number(p[1]) || 0)
        root.tx = Math.max(0, Number(p[2]) || 0)
        root.memUsed = Math.max(0, Number(p[3]) || 0)
        root.memTotal = Math.max(0, Number(p[4]) || 0)
        root.cpuTemp = Math.max(0, Math.min(150, Number(p[5]) || 0))
        root.gpuTemp = Math.max(0, Math.min(150, Number(p[6]) || 0))
        root.cpuTempHistory = root.pushed(root.cpuTempHistory, root.cpuTemp)
        root.gpuTempHistory = root.pushed(root.gpuTempHistory, root.gpuTemp)
        root.cpuHistory = root.pushed(root.cpuHistory, root.cpu)
        root.memHistory = root.pushed(root.memHistory, root.memTotal > 0 ? 100 * root.memUsed / root.memTotal : 0)
        root.rxHistory = root.pushed(root.rxHistory, root.rx)
        root.txHistory = root.pushed(root.txHistory, root.tx)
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
      Slot { anchors.verticalCenter: parent.verticalCenter; text: root.cpu + "%"; widest: "100%" }
    }

    // Memory: used (MemTotal - MemAvailable) / total, in GB.
    Row {
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(4)
      Text {
        textFormat: Text.PlainText
        anchors.verticalCenter: parent.verticalCenter
        text: "\u{EFC5}"   // a RAM stick, unlike the CPU chip
        color: root.fg
        font.family: root.bar ? root.bar.fontFamily : Style.font.family
        font.pixelSize: Style.font.icon
      }
      Slot { anchors.verticalCenter: parent.verticalCenter; text: root.gib(root.memUsed) + "/" + Math.round(root.memTotal / 1048576) + "G"; widest: "99.9/99G" }
    }

    // Upload over download, two small lines, like iStat Menus.
    Column {
      anchors.verticalCenter: parent.verticalCenter
      spacing: -Style.space(2)
      Slot { text: "↑" + root.rate(root.tx); widest: "↑999K"; small: true }
      Slot { text: "↓" + root.rate(root.rx); widest: "↓999K"; small: true }
    }
  }

  // A number, optionally in a fixed-width slot (see fixedSlots).
  component Slot: Item {
    property alias text: value.text
    property alias widest: probe.text
    property bool alignRight: false
    property bool small: false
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
      font.pixelSize: parent.small ? Style.font.caption : Style.font.body
      font.features: { "tnum": 1 }
    }
  }

  Process {
    running: root.popupOpen
    command: [Quickshell.env("HOME") + "/.local/bin/sysload-top"]
    stdout: SplitParser {
      onRead: function(line) {
        try {
          var data = JSON.parse(String(line))
          if (data && Array.isArray(data.apps)) root.apps = data.apps.slice(0, 20)
        } catch (e) {}
      }
    }
  }

  function gib(kb) { return (kb / 1048576).toFixed(1) }
  function mib(mb) { return mb >= 1024 ? (mb / 1024).toFixed(1) + " GB" : Math.round(mb) + " MB" }
  function maxOf(a, b) {
    var m = 1
    for (var i = 0; i < a.length; i++) m = Math.max(m, a[i])
    for (var j = 0; j < (b ? b.length : 0); j++) m = Math.max(m, b[j])
    return m
  }

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: root.popupOpen = !root.popupOpen
  }

  readonly property color popText: Commons.Color.popups.text
  readonly property color accent: Commons.Color.accent

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(360))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(10)

      Graph {
        label: "CPU"
        value: root.cpu + "%"
        values: root.cpuHistory
        maxValue: 100
      }
      Graph {
        label: "Memory"
        value: root.gib(root.memUsed) + " / " + root.gib(root.memTotal) + " GB"
        values: root.memHistory
        maxValue: 100
      }
      Graph {
        label: "Network"
        value: "↓" + root.rate(root.rx) + "  ↑" + root.rate(root.tx)
        values: root.rxHistory
        second: root.txHistory
        maxValue: root.maxOf(root.rxHistory, root.txHistory)
      }
      Graph {
        visible: root.cpuTemp > 0
        label: "Temperature"
        value: "CPU " + root.cpuTemp + "°" + (root.gpuTemp > 0 ? "  GPU " + root.gpuTemp + "°" : "")
        values: root.cpuTempHistory
        second: root.gpuTemp > 0 ? root.gpuTempHistory : null
        maxValue: 100
      }

      Rectangle { width: parent.width; height: 1; color: root.popText; opacity: 0.12 }

      // Header: click CPU or Memory to sort the list by that column.
      Item {
        width: column.width
        height: Math.max(topLabel.implicitHeight, cpuHead.implicitHeight)
        PopText { id: topLabel; text: "Top apps"; opacity: 0.6; font.pixelSize: Style.font.caption }
        SortHead { id: cpuHead; anchors.right: memHead.left; anchors.rightMargin: Style.space(12); width: cpuProbe.implicitWidth; key: "cpu"; text: "CPU" }
        SortHead { id: memHead; anchors.right: parent.right; width: memProbe.implicitWidth; key: "mem"; text: "Memory" }
      }

      Repeater {
        model: root.sortedApps
        Item {
          required property var modelData
          width: column.width
          height: appName.implicitHeight
          PopText {
            id: appName
            anchors.left: parent.left
            anchors.right: appCpu.left
            anchors.rightMargin: Style.space(8)
            elide: Text.ElideRight
            text: modelData.name
          }
          PopText {
            id: appCpu
            anchors.right: appMem.left
            anchors.rightMargin: Style.space(12)
            width: cpuProbe.implicitWidth
            horizontalAlignment: Text.AlignRight
            text: Number(modelData.cpu).toFixed(1) + "%"
            opacity: root.sortBy === "cpu" ? 1 : 0.6
          }
          PopText {
            id: appMem
            anchors.right: parent.right
            width: memProbe.implicitWidth
            horizontalAlignment: Text.AlignRight
            opacity: root.sortBy === "mem" ? 1 : 0.6
            text: root.mib(Number(modelData.mem))
          }
        }
      }
      PopText { visible: root.apps.length === 0; opacity: 0.6; text: "…" }

      PopText { id: cpuProbe; visible: false; text: "100.0%" }
      PopText { id: memProbe; visible: false; text: "99.9 GB" }

      PopText {
        text: "Open btop"
        color: root.accent
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            root.popupOpen = false
            Quickshell.execDetached(["omarchy-launch-or-focus-tui", "btop"])
          }
        }
      }
    }
  }

  // A column header that sorts the top apps by its key; the active one is in the accent color.
  component SortHead: PopText {
    property string key
    readonly property bool current: root.sortBy === key
    horizontalAlignment: Text.AlignRight
    font.pixelSize: Style.font.caption
    color: current ? root.accent : root.popText
    opacity: current ? 1 : 0.6
    MouseArea {
      anchors.fill: parent
      anchors.margins: -Style.space(4)
      cursorShape: Qt.PointingHandCursor
      onClicked: root.sortBy = parent.key
    }
  }

  component PopText: Text {
    textFormat: Text.PlainText
    color: root.popText
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    font.features: { "tnum": 1 }
  }

  // A label and value over a filled line of the last two minutes; with "second",
  // a second line (upload) is drawn over it.
  component Graph: Column {
    id: graph
    property string label
    property string value
    property var values: []
    property var second: null
    property real maxValue: 100
    width: parent ? parent.width : 0
    spacing: Style.space(4)

    Item {
      width: parent.width
      height: graphLabel.implicitHeight
      PopText { id: graphLabel; text: graph.label; opacity: 0.6 }
      PopText { anchors.right: parent.right; text: graph.value }
    }
    Canvas {
      id: canvas
      width: parent.width
      height: Style.space(36)
      property var a: graph.values
      property var b: graph.second
      property real ceiling: graph.maxValue
      onAChanged: requestPaint()
      onBChanged: requestPaint()
      onCeilingChanged: requestPaint()
      onWidthChanged: requestPaint()
      function line(ctx, list, color, fill) {
        if (!list || list.length < 2) return
        var n = root.historySize - 1
        var step = width / n
        var x0 = width - (list.length - 1) * step
        ctx.beginPath()
        for (var i = 0; i < list.length; i++) {
          var x = x0 + i * step
          var y = height - 1 - (height - 2) * Math.min(1, list[i] / Math.max(1, ceiling))
          if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y)
        }
        ctx.strokeStyle = color
        ctx.lineWidth = 1.5
        ctx.stroke()
        if (fill) {
          ctx.lineTo(width, height)
          ctx.lineTo(x0, height)
          ctx.closePath()
          ctx.fillStyle = Qt.rgba(color.r, color.g, color.b, 0.18)
          ctx.fill()
        }
      }
      onPaint: {
        var ctx = getContext("2d")
        ctx.reset()
        ctx.fillStyle = Qt.rgba(root.popText.r, root.popText.g, root.popText.b, 0.05)
        ctx.fillRect(0, 0, width, height)
        line(ctx, a, root.accent, true)
        line(ctx, b, root.popText, false)
      }
    }
  }
}
