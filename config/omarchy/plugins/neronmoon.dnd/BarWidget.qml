import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// A moon on the bar while Do Not Disturb is on, like the Focus icon on macOS;
// nothing at all while it is off. Click it to let notifications through again.
// Turned on from the spotlight ("Не беспокоить") or omarchy-toggle-notification-silencing.
// Plugins don't get the notification service, so the state comes from the
// file it keeps (quiet.json, rewritten on every change and watched here) and
// the switch goes through its IPC.
BarWidget {
  id: root
  moduleName: "neronmoon.dnd"

  property bool dnd: false

  visible: dnd
  implicitWidth: dnd ? button.implicitWidth : 0
  implicitHeight: button.implicitHeight

  FileView {
    path: Quickshell.env("HOME") + "/.local/state/omarchy/notifications/quiet.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try { root.dnd = JSON.parse(text()).dnd === true } catch (e) { root.dnd = false }
    }
    onLoadFailed: root.dnd = false
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // Font Awesome's solid moon: a filled crescent lit on the left, like macOS's moon.fill.
    text: ""
    tooltipText: "Не беспокоить. Клик — снова показывать уведомления"
    onPressed: function(b) { Quickshell.execDetached(["omarchy-toggle-notification-silencing"]) }
  }
}
