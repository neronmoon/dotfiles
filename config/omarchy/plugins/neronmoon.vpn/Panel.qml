import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The VPN popup: one row per profile. Click a disconnected one and a field for
// the code appears under it; Enter connects. Click a connected one to
// disconnect. BarWidget.qml holds the state and runs ~/.local/bin/vpn.
Panel {
  id: root
  moduleName: "neronmoon.vpn"
  ipcTarget: "neronmoon.vpn"
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root
  readonly property var host: hostWidget
  readonly property color fg: bar ? bar.foreground : Commons.Color.foreground
  readonly property string family: bar ? bar.fontFamily : Style.font.family
  readonly property int rowHeight: Style.space(34)

  onOpenedChanged: {
    if (opened && host) {
      host.refresh()
      if (host.prompting) Qt.callLater(focusCode)
    }
  }

  function focusCode() { if (column.codeField) column.codeField.forceActiveFocus() }

  function stateText(state, name) {
    if (host && host.busy === name) return "подключаюсь…"
    if (state === "connected") return "подключён"
    if (state === "connecting") return "подключаюсь…"
    return ""
  }

  function dotColor(state, name) {
    if (state === "connected") return "#28c840"
    if (state === "connecting" || (host && host.busy === name)) return "#febc2e"
    return Qt.rgba(fg.r, fg.g, fg.b, 0.3)
  }

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.barIdentity
    bar: root.bar
    open: root.opened
    centerOnBar: false
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(280))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: FocusScope {
      implicitHeight: column.implicitHeight
      anchors.fill: parent
      Keys.onEscapePressed: root.close()

      Column {
        id: column
        width: parent.width
        spacing: Style.space(2)
        property var codeField: null

        Text {
          visible: !root.host || root.host.profiles.length === 0
          width: parent.width
          height: root.rowHeight
          verticalAlignment: Text.AlignVCenter
          text: "Нет профилей: положи .ovpn в ~/.config/vpn и запусти vpn import"
          wrapMode: Text.Wrap
          color: root.fg
          opacity: 0.6
          font.family: root.family
          font.pixelSize: Style.font.body
        }

        Repeater {
          model: root.host ? root.host.profiles : []

          Column {
            id: entry
            required property var modelData
            readonly property bool asking: root.host && root.host.prompting === modelData.name
            width: column.width
            spacing: Style.space(4)

            Rectangle {
              width: parent.width
              height: root.rowHeight
              radius: Style.space(6)
              color: hover.hovered ? Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.08) : "transparent"

              HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
              TapHandler {
                onTapped: {
                  root.host.pick(entry.modelData.name)
                  if (entry.asking) Qt.callLater(root.focusCode)
                }
              }

              Rectangle {
                id: dot
                anchors.left: parent.left
                anchors.leftMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                width: Style.space(8)
                height: width
                radius: width / 2
                color: root.dotColor(entry.modelData.state, entry.modelData.name)
              }
              Text {
                anchors.left: dot.right
                anchors.leftMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                text: entry.modelData.name
                color: root.fg
                font.family: root.family
                font.pixelSize: Style.font.body
              }
              Text {
                anchors.right: parent.right
                anchors.rightMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                text: root.stateText(entry.modelData.state, entry.modelData.name)
                color: root.fg
                opacity: 0.55
                font.family: root.family
                font.pixelSize: Style.font.bodySmall
              }
            }

            Rectangle {
              visible: entry.asking
              width: parent.width
              height: root.rowHeight
              radius: Style.space(6)
              color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.06)
              border.width: 1
              border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.2)

              TextInput {
                id: code
                anchors.fill: parent
                anchors.leftMargin: Style.space(10)
                anchors.rightMargin: Style.space(10)
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password
                passwordCharacter: "•"
                color: root.fg
                font.family: root.family
                font.pixelSize: Style.font.body
                enabled: !root.host || root.host.busy === ""
                Component.onCompleted: if (entry.asking) column.codeField = code
                onVisibleChanged: {
                  if (visible) { column.codeField = code; text = "" }
                }
                Keys.onReturnPressed: root.host.connectTo(entry.modelData.name, text)
                Keys.onEnterPressed: root.host.connectTo(entry.modelData.name, text)
                Keys.onEscapePressed: root.close()

                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  visible: code.text.length === 0
                  text: "Код из аутентификатора, Enter"
                  color: root.fg
                  opacity: 0.4
                  font: code.font
                }
              }
            }
          }
        }

        Text {
          visible: !!root.host && root.host.error !== ""
          width: parent.width
          topPadding: Style.space(4)
          text: root.host ? root.host.error : ""
          wrapMode: Text.Wrap
          color: "#ff5f57"
          font.family: root.family
          font.pixelSize: Style.font.bodySmall
        }
      }
    }
  }
}
