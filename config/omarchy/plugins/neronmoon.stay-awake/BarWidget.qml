import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// A coffee cup on the bar, always there, like Amphetamine on macOS. Click it
// to keep the machine awake: Omarchy's own stay-awake turns off the screensaver,
// screen off and lock, and stay-awake-inhibit.service holds a systemd inhibitor
// against sleep, hibernation and the lid switch. Click again to allow idle.
// The state is Omarchy's file (~/.local/state/omarchy/indicators/stay-awake),
// so "omarchy toggle idle" and Omarchy's own indicator stay in step with the cup.
// (Plugins don't get Omarchy's idle service, so the file and the CLI are the API.)
BarWidget {
  id: root
  moduleName: "neronmoon.stay-awake"

  readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/omarchy/indicators"
  property bool awake: false
  property bool known: false

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  function refresh() {
    if (!probe.running) probe.running = true
  }

  function syncInhibitor() {
    Quickshell.execDetached(["systemctl", "--user", root.awake ? "start" : "stop", "stay-awake-inhibit.service"])
  }

  onAwakeChanged: if (known) syncInhibitor()

  Process {
    id: probe
    command: ["test", "-e", root.stateDir + "/stay-awake"]
    onExited: function(code) {
      var first = !root.known
      root.awake = code === 0
      root.known = true
      if (first) root.syncInhibitor()
    }
  }

  // The state file appears and disappears, so watch it by polling cheaply.
  Timer {
    interval: 2000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  Process {
    id: toggler
    command: ["omarchy-toggle-idle", "toggle"]
    onExited: root.refresh()
  }

  // Plain text button: "!!!" while the system must stay awake, "zzz" while it may
  // sleep, at the size of the battery percentage (an icon slot squeezes three characters).
  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.awake ? "!!!" : "zzz"
    active: root.awake
    tooltipText: root.awake ? "Не засыпать: вкл. Клик — разрешить сон" : "Не засыпать: выкл. Клик — не гасить экран и не спать"
    onPressed: function(b) {
      root.awake = !root.awake
      if (!toggler.running) toggler.running = true
    }
  }
}
