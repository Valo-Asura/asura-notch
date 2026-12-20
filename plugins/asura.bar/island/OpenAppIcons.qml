import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons

// One target per open window, including the other workspaces. Allow
// scrolling after the slots reach their minimum usable width.
Flickable {
  id: icons
  required property var bar
  required property real availableWidth
  readonly property var active: ToplevelManager.activeToplevel
  readonly property var windows: {
    if (!enabled || bar.vertical) return []
    const out = []
    for (const client of Hyprland.toplevels.values) {
      const win = client?.wayland
      if (!win || win.parent || !win.appId) continue
      out.push(client)
    }
    return out.sort((a, b) => (a.workspace?.id ?? 0) - (b.workspace?.id ?? 0))
  }
  readonly property real slot: Math.max(Style.space(21), Math.min(Style.space(29),
    Math.floor(availableWidth / Math.max(1, windows.length))))
  readonly property int focusIndex: windows.findIndex(w => w?.wayland === active)
  implicitWidth: Math.min(availableWidth, slot * windows.length)
  implicitHeight: Style.space(26)
  contentWidth: slot * windows.length
  contentHeight: height
  visible: enabled && windows.length > 0 && availableWidth >= Style.space(21)
  clip: true
  interactive: contentWidth > width
  boundsBehavior: Flickable.StopAtBounds
  flickableDirection: Flickable.HorizontalFlick

  function revealActive() {
    const left = focusIndex * slot
    if (focusIndex >= 0 && left < contentX) contentX = left
    if (focusIndex >= 0 && left + slot > contentX + width) contentX = left + slot - width
    contentX = Math.max(0, Math.min(contentX, contentWidth - width))
  }
  onFocusIndexChanged: Qt.callLater(revealActive)
  onWidthChanged: Qt.callLater(revealActive)
  onContentWidthChanged: Qt.callLater(revealActive)

  function iconFor(id, entry) {
    const icon = String(entry?.icon || "")
    if (icon.startsWith("/")) return Util.fileUrl(icon)
    for (const key of [icon, id, id.split(".").pop().toLowerCase()]) {
      if (!key || key.includes("/")) continue
      const themed = Quickshell.iconPath(key, true)
      if (themed) return themed
    }
    return ""
  }

  function focusClient(client) {
    if (!client?.wayland) return
    // A minimized window lives on Omarchy's special workspace.
    if (client.workspace?.name === "special:minimized") {
      const ws = Hyprland.focusedMonitor?.activeWorkspace?.id || 0
      const address = String(client.address || "").replace(/^0x/, "")
      if (ws > 0 && /^[a-f0-9]+$/i.test(address)) {
        const target = 'window = "address:0x' + address + '"'
        Hyprland.dispatch('hl.dsp.window.move({ workspace = "' + ws + '", ' + target + ' })')
        Hyprland.dispatch('hl.dsp.focus({ ' + target + ' })')
        return
      }
    }
    client.wayland.activate()
  }

  Row {
    Repeater {
      model: icons.windows
      Rectangle {
        id: chip
        required property var modelData
        readonly property var win: modelData?.wayland ?? null
        readonly property string appId: String(win?.appId || "")
        readonly property var entry: appId ? DesktopEntries.heuristicLookup(appId) : null
        readonly property string name: String(entry?.name || appId.split(".").pop())
        readonly property bool focused: !!win && icons.active === win
        readonly property bool tooltipHovered: pointer.containsMouse
        width: icons.slot
        height: icons.height
        radius: Style.space(8)
        color: tooltipHovered ? "#423a37" : focused ? "#2d2b2b" : "transparent"
        Behavior on color { ColorAnimation { duration: Style.duration(120) } }
        Image {
          id: logo
          anchors.centerIn: parent
          anchors.verticalCenterOffset: -Style.space(1)
          width: Math.min(Style.space(18), chip.width - Style.space(3))
          height: width
          sourceSize: Qt.size(width * 2, height * 2)
          source: icons.iconFor(chip.appId, chip.entry)
          fillMode: Image.PreserveAspectFit
          smooth: true
          mipmap: true
        }
        Text {
          visible: logo.status !== Image.Ready
          anchors.centerIn: parent
          text: chip.name.slice(0, 1).toUpperCase() || "?"
          textFormat: Text.PlainText
          color: "#efe5da"
          font.bold: true
          font.pixelSize: Style.font.body
        }
        Rectangle {
          visible: chip.focused
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.bottom: parent.bottom
          width: Style.space(10)
          height: Style.space(2)
          radius: height / 2
          color: "#ef9776"
        }
        MouseArea {
          id: pointer
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          acceptedButtons: Qt.LeftButton | Qt.MiddleButton
          onClicked: event => {
            if (!chip.win) return
            if (event.button === Qt.MiddleButton) chip.win.close()
            else icons.focusClient(chip.modelData)
          }
          onWheel: event => {
            const delta = event.angleDelta.y || event.angleDelta.x
            event.accepted = icons.interactive && delta !== 0
            if (event.accepted) icons.contentX = Math.min(icons.contentWidth - icons.width,
              Math.max(0, icons.contentX - Math.sign(delta) * icons.slot * 2))
          }
          onEntered: if (chip.win) icons.bar.showTooltip(chip, String(chip.win.title || chip.name).replace(/[\r\n]+/g, " ").slice(0, 88))
          onExited: if (icons.bar) icons.bar.hideTooltip(chip)
        }
      }
    }
  }
}
