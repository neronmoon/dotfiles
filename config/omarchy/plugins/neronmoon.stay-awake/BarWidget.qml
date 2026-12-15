import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// "!!!" on the bar while the machine is kept awake, like the DnD moon.
// Omarchy's own stay-awake turns off the screensaver, screen off and lock, and
// stay-awake-inhibit.service holds a systemd inhibitor against sleep,
// hibernation and the lid switch. Click the "!!!" to allow idle again.
// The state is Omarchy's file (~/.local/state/omarchy/indicators/stay-awake),
// so "omarchy toggle idle" and Omarchy's own indicator stay in step with this widget.
// (Plugins don't get Omarchy's idle service, so the file and the CLI are the API.)
BarWidget {
  id: root
  moduleName: "neronmoon.stay-awake"

  readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/omarchy/indicators"
  property bool awake: false
  property bool known: false

  implicitWidth: root.awake ? button.implicitWidth : 0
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

  // Like the DnD moon: "!!!" on the bar only while the system must stay awake,
  // nothing at all otherwise. Click it to allow sleep again. Turned on with
  // "omarchy toggle idle" (or Omarchy's menu); the timers above keep running
  // while hidden, so the inhibitor follows the state either way.
  visible: root.awake
  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "!!!"
    active: true
    tooltipText: "Не засыпать: вкл. Клик — разрешить сон"
    onPressed: function(b) {
      root.awake = false
      if (!toggler.running) toggler.running = true
    }
  }
}
