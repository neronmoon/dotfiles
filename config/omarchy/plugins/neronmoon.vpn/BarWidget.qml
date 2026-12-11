import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// VPN on the bar, like the macOS menu bar item: the boxed "VPN" badge, and
// the profile name beside it while connected; it pulses while it connects. Click it for the
// list of profiles (Panel.qml): pick one, type the 6-digit code, Enter.
// Everything goes through ~/.local/bin/vpn (NetworkManager + OpenVPN); the
// code typed in the popup is the password.
// NetworkManager's own events (nmcli monitor) keep the state current.
BarWidget {
  id: root
  moduleName: "neronmoon.vpn"

  readonly property string vpnBin: Quickshell.env("HOME") + "/.local/bin/vpn"
  property var profiles: []
  // Profile asking for its code in the popup, or "".
  property string prompting: ""
  property string busy: ""
  property string error: ""
  // Profiles the user disconnected on purpose: no "dropped" notification for them.
  property var stopping: ({})

  readonly property var current: {
    for (var i = 0; i < profiles.length; i++) if (profiles[i].state !== "disconnected") return profiles[i]
    return null
  }
  readonly property bool connected: current !== null && current.state === "connected"
  readonly property bool connecting: busy !== "" || (current !== null && current.state === "connecting")

  function refresh() { if (!lister.running) lister.running = true; else again.restart() }

  function stateOf(name) {
    for (var i = 0; i < profiles.length; i++) if (profiles[i].name === name) return profiles[i].state
    return "disconnected"
  }

  function pick(name) {
    root.error = ""
    if (root.stateOf(name) !== "disconnected") {
      root.stopping[name] = true
      Quickshell.execDetached([root.vpnBin, "down", name])
      root.prompting = ""
    } else {
      root.prompting = root.prompting === name ? "" : name
    }
  }

  function connectTo(name, code) {
    code = String(code || "").trim()
    if (!code || root.busy) return
    root.error = ""
    root.busy = name
    upper.command = [root.vpnBin, "up", name, code]
    upper.running = true
  }

  function setProfiles(list) {
    var before = {}
    for (var i = 0; i < root.profiles.length; i++) before[root.profiles[i].name] = root.profiles[i].state
    for (var j = 0; j < list.length; j++) {
      var p = list[j]
      if (before[p.name] === "connected" && p.state === "disconnected" && !root.stopping[p.name]) {
        // A dropped tunnel can't come back by itself: the next connect needs a fresh code.
        root.prompting = p.name
        Quickshell.execDetached(["notify-send", "-a", "VPN", "-u", "critical",
          "VPN " + p.name + " отключился", "Кликни по значку VPN и введи новый код"])
      }
      if (p.state === "disconnected") delete root.stopping[p.name]
    }
    root.profiles = list
  }

  Process {
    id: lister
    command: [root.vpnBin, "list"]
    stdout: StdioCollector {
      onStreamFinished: {
        try { root.setProfiles(JSON.parse(text)) } catch (e) {}
      }
    }
  }

  Process {
    id: upper
    stderr: StdioCollector { id: upErr }
    onExited: function(code) {
      settle.ok = code === 0
      settle.restart()
    }
  }
  Timer {
    id: settle
    property bool ok: false
    interval: 150
    onTriggered: {
      root.busy = ""
      if (ok) { root.prompting = ""; root.close() }
      else root.error = String(upErr.text || "Не удалось подключиться").trim().split("\n").pop()
      root.refresh()
    }
  }

  // NetworkManager prints a line on every change; one refresh per burst.
  Process {
    id: monitor
    command: ["nmcli", "monitor"]
    running: true
    stdout: SplitParser { onRead: again.restart() }
    onExited: restartMonitor.start()
  }
  Timer { id: restartMonitor; interval: 5000; onTriggered: monitor.running = true }
  Timer { id: again; interval: 300; onTriggered: root.refresh() }
  Timer { interval: 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }

  // ---- Popup: the shell routes summon/hide through open/close/opened here.
  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false
  function open() { if (panelLoader.item) panelLoader.item.open() }
  function close() { if (panelLoader.item) panelLoader.item.close() }
  function togglePanel() { if (panelLoader.item) panelLoader.item.toggle() }
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false
  function closeForPopoutSwitch() { if (panelLoader.item) panelLoader.item.closeForPopoutSwitch() }

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    target.bar = root.bar
    target.anchorItem = button
    target.hostWidget = root
  }
  onBarChanged: injectPanel()

  Loader {
    id: panelLoader
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: { root.injectPanel(); Qt.callLater(root.injectPanel) }
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // The macOS VPN badge: "VPN" in a rounded box, dimmed while off, pulsing while
  // it connects, with the profile name beside it while connected.
  readonly property color ink: root.bar ? root.bar.barForeground : Commons.Color.foreground
  readonly property real gap: Style.spaceReal(6)

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    labelVisible: false
    hasVisualContent: true
    fixedWidth: content.implicitWidth + scaledHorizontalMargin * 2
    tooltipText: root.connected ? "VPN: " + root.current.name
               : root.connecting ? "VPN: подключаюсь…" : "VPN: отключён"
    onPressed: function(b) { root.togglePanel() }
  }

  Row {
    id: content
    anchors.centerIn: parent
    spacing: root.gap
    scale: button.pressScale
    opacity: root.connected || root.connecting ? 1 : 0.55

    Rectangle {
      id: badge
      anchors.verticalCenter: parent.verticalCenter
      width: badgeText.implicitWidth + Style.spaceReal(6)
      height: badgeText.implicitHeight + Style.spaceReal(1)
      radius: Style.spaceReal(3)
      color: "transparent"
      border.width: Math.max(1, Style.spaceReal(1.25))
      border.color: root.ink

      Text {
        id: badgeText
        anchors.centerIn: parent
        text: "VPN"
        color: root.ink
        font.family: root.bar ? root.bar.fontFamily : Style.font.family
        font.pixelSize: Math.round(Style.font.body * 0.62)
        font.bold: true
        font.letterSpacing: 0.3
      }
    }

    Text {
      anchors.verticalCenter: parent.verticalCenter
      visible: root.connected
      text: root.connected ? root.current.name : ""
      color: root.ink
      font.family: root.bar ? root.bar.fontFamily : Style.font.family
      font.pixelSize: Style.font.body
    }

    SequentialAnimation on opacity {
      running: root.connecting
      loops: Animation.Infinite
      NumberAnimation { to: 0.3; duration: 500 }
      NumberAnimation { to: 1; duration: 500 }
      onRunningChanged: if (!running) content.opacity = Qt.binding(function() { return root.connected || root.connecting ? 1 : 0.55 })
    }
  }
}
