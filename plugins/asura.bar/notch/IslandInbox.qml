import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

Rectangle {
  id: inbox
  required property var island
  property bool history: false
  property var incoming: []
  readonly property var entries: incoming.filter(n => n && n.ts>bar.generalCutoff)
  onHistoryChanged: incoming = []
  radius: 24
  color: "#222224"
  readonly property var strings: island.strings
  readonly property var bar: island.bar

  // The public notifications proxy exposes DND, not the deck. Read only
  // the requested local view, never replay or mark a notification as read.
  FileView {
    path: inbox.bar.stateHome + "/omarchy/notifications/" + (inbox.history ? "history" : "live") + ".json"
    watchChanges: true; printErrors: false
    onFileChanged: reload()
    onLoadFailed: inbox.incoming = []
    onLoaded: {
      const raw = text()
      try {
        const rows = raw.length <= 2097152 ? JSON.parse(raw) : []
        inbox.incoming = Array.isArray(rows) ? (inbox.history ? rows.slice(0, 32) : rows.slice(-32).reverse()) : []
      } catch (err) { inbox.incoming = [] }
    }
  }
  Rectangle {
    x: 5; y: 5; width: parent.width - 120; height: 32; radius: 16
    color: "#151517"
    IslandText {
      anchors.fill: parent
      text: inbox.strings.t(inbox.history ? "history" : "notifications")
      font.bold: true
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: inbox.history = !inbox.history }
  }
  IslandButton {
    x: parent.width - 73; y: 5; width: 32; height: 32
    surface: "#171719"; glyphSize: 18; ink: accent
    glyph: inbox.bar.dndActive ? "󰂛" : "󰂜"
    label: inbox.strings.t("silent")
    onInvoked: if (inbox.bar.notificationService) inbox.bar.notificationService.setDoNotDisturb(!inbox.bar.dndActive)
  }
  IslandButton {
    x: parent.width - 37; y: 5; width: 32; height: 32
    surface: "#171719"; glyphSize: 18; ink: accent
    glyph: inbox.history ? "󰂜" : "󰋚"; chosen: inbox.history
    label: inbox.strings.t(inbox.history ? "notifications" : "history")
    onInvoked: inbox.history = !inbox.history
  }
  IslandButton {
    x: parent.width - 111; y: 5; width: 32; height: 32; radius: 16
    surface: "#171719"; glyphSize: 17; ink: accent
    glyph: "󰆴"; label: "Clear all notifications"
    onInvoked: inbox.bar.clearInbox(false)
  }
  Brand {
    x: 6; y: 44; width: parent.width-12; height: parent.height-51
    visible: !inbox.entries.length
  }
  ListView {
    id: list
    x: 7; y: 44; width: parent.width - 14; height: parent.height - 54
    visible: inbox.entries.length > 0
    boundsBehavior: Flickable.StopAtBounds
    clip: true; spacing: 5
    model: inbox.entries
    delegate: Rectangle {
      required property var modelData
      width: list.width; height: 76; radius: 16; color: "#19191b"
      Column {
        x: 12; y: 8; width: parent.width - 24; spacing: 2
        IslandText { width: parent.width; horizontalAlignment: Text.AlignLeft; font.pixelSize: 12; color: "#ee9778"; text: String(modelData?.app || "").slice(0, 60) }
        IslandText { width: parent.width; horizontalAlignment: Text.AlignLeft; font.bold: true; text: String(modelData?.summary || "").slice(0, 180) }
        IslandText { width: parent.width; horizontalAlignment: Text.AlignLeft; font.pixelSize: 13; color: "#cfc4bc"; text: String(modelData?.body || "").replace(/[\r\n]+/g, " ").slice(0, 220) }
      }
    }
  }
}
