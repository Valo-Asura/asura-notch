import QtQuick
import Quickshell.Widgets
import Quickshell.Io
import qs.Commons

Item {
  id: assistant
  required property var island
  readonly property var feed: island.bar.assistantFeed
  property var rawLive: []
  readonly property var live: rawLive.filter(row => row.ts > feed.bar.aiCutoff)
  property var rawPast: []
  readonly property var past: rawPast.filter(row => row.ts > feed.bar.aiCutoff)
  property bool liveOnly: false
  readonly property var messages: liveOnly ? live : recent
  readonly property var recent: {
    const merged = live.slice()
    for (const row of past) if (!merged.some(n=>n.key === row.key)) merged.push(row)
    return merged.sort((a,b)=>b.ts-a.ts)
  }
  Component.onCompleted: { feed.showing=true; feed.seen=feed.newest }
  Component.onDestruction: if (feed) feed.showing=false
  Connections { target: assistant.feed; function onNewestChanged() { assistant.feed.seen=assistant.feed.newest } }
  FileView {
    path: assistant.feed.dir+"live.json"; watchChanges: true; printErrors: false
    onFileChanged: reload()
    onLoaded: assistant.rawLive=assistant.feed.selectRows(text())
    onLoadFailed: assistant.rawLive=[]
  }
  FileView {
    path: assistant.feed.dir+"history.json"; watchChanges: true; printErrors: false
    onFileChanged: reload()
    onLoaded: assistant.rawPast=assistant.feed.selectRows(text())
    onLoadFailed: assistant.rawPast=[]
  }
  Rectangle {
    x: 0; y: 6; width: 248; height: 350; radius: 24; color: "#211f21"
    ClippingRectangle {
      x: 18; y: 17; width: 61; height: 61; radius: 21; color: "#352723"
      Image { anchors.fill: parent; anchors.margins: 8; source: "butterfly.svg"; sourceSize: Qt.size(128,128); mipmap: true }
    }
    IslandText { x: 19; y: 93; text: "AI Assistant"; font.bold: true; font.pixelSize: 22 }
    IslandText { x: 20; y: 126; text: "Desktop notifications"; color: "#c0b4ac" }
    Column {
      x: 18; y: 168; spacing: 8
      Action { width: 212; selected: !assistant.liveOnly; glyph: "󰋚"; title: "Recent  ·  "+assistant.recent.length; onInvoked: assistant.liveOnly=false }
      Action { width: 212; selected: assistant.liveOnly; glyph: "󰂚"; title: "Live  ·  "+assistant.live.length; onInvoked: assistant.liveOnly=true }
    }
    Action { x: 18; y: 295; width: 212; glyph: "󰚩"; title: "Open Omarchy Agents"; onInvoked: assistant.island.launch("omarchy-shell shell summon omarchy.agents '{}'") }
  }
  Rectangle {
    x: 257; y: 6; width: 581; height: 350; radius: 24; color: "#202022"
    IslandText { x: 19; y: 17; text: assistant.liveOnly ? "Live alerts" : "Recent alerts"; font.pixelSize: 17; font.bold: true }
    Action {
      anchors.right: parent.right; anchors.rightMargin: 12; y: 9
      glyph: "󰆴"; title: "Clear all"; enabled: assistant.recent.length>0
      onInvoked: assistant.island.bar.clearInbox(true)
    }
    Column {
      visible: assistant.messages.length===0
      anchors.centerIn: parent; anchors.verticalCenterOffset: 11; spacing: 12
      IslandText { anchors.horizontalCenter: parent.horizontalCenter; text: "󰂜"; font.family: Style.font.family; font.pixelSize: 47; color: "#dd8d70" }
      IslandText { anchors.horizontalCenter: parent.horizontalCenter; text: "No AI alerts here yet"; font.pixelSize: 17; font.bold: true }
      IslandText { text: "Notifications from Codex, ChatGPT, Antigravity and other\nAI apps will appear here when they reach Omarchy."; maximumLineCount: 2; lineHeight: 1.25; color: "#c4b7ae" }
    }
    ListView {
      id: list
      x: 12; y: 50; width: parent.width-24; height: 289
      spacing: 7; clip: true; boundsBehavior: Flickable.StopAtBounds
      model: assistant.messages
      delegate: Rectangle {
        required property var modelData
        width: list.width; height: 91; radius: 14; color: "#171719"
        IslandText { x: 15; y: 11; width: 314; horizontalAlignment: Text.AlignLeft; text: modelData.app; font.bold: true; color: "#ef9a77" }
        IslandText { anchors.right: parent.right; anchors.rightMargin: 15; y: 11; text: modelData.ts ? Qt.formatDateTime(new Date(modelData.ts*1000), "ddd d MMM  hh:mm") : ""; font.pixelSize: 12; color: "#afa39a" }
        IslandText { x: 15; y: 34; width: parent.width-30; horizontalAlignment: Text.AlignLeft; text: modelData.summary; font.bold: true }
        IslandText { x: 15; y: 57; width: parent.width-30; horizontalAlignment: Text.AlignLeft; text: modelData.body; color: "#cdbfb4"; font.pixelSize: 13 }
      }
    }
  }
}
