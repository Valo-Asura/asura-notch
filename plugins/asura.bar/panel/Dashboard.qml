import QtQuick
import qs.Commons

Item {
  id: dash
  required property var island
  implicitWidth: 926; implicitHeight: island.designHeight
  readonly property int tab: island.tab
  readonly property var bar: island.bar
  readonly property var feed: bar.assistantFeed
  readonly property var pages: [homePage, wallpapersPage, systemPage, assistantPage, focusPage]
  Rectangle { x: 68; y: 6; width: 1; height: dash.height-22; color: "#403733" }
  Column {
    x: 12; y: 6; spacing: 9
    Repeater {
      model: [
        {icon:"flame.svg", title:"Dashboard"},
        {icon:"landscape.svg", title:"Wallpapers"},
        {icon:"monitor.svg", title:"System"},
        {icon:"butterfly.svg", title:"AI Assistant"},
        {icon:"stopwatch.svg", title:"Focus and to-do"}
      ]
      RailIcon {
        required property var modelData
        required property int index
        chosen: index===dash.tab
        label: modelData.title
        icon: modelData.icon
        alert: index===3 && dash.feed.unread && !dash.bar.dndActive
        onInvoked: dash.island.tab=index
      }
    }
  }
  IslandButton {
    x: 12; y: dash.height-63; glyph: "󰒓"; label: dash.island.strings.t("control")
    onInvoked: {
      dash.island.close()
      dash.bar.toggleControlCenter(dash.island.panel.contentItem)
    }
  }
  Loader {
    id: page
    x: 78; y: 0; width: 838; height: dash.height-10
    sourceComponent: dash.pages[dash.tab]
    onLoaded: reveal.restart()
    NumberAnimation { id: reveal; target: page; property: "opacity"; from: .52; to: 1; duration: Style.duration(145) }
  }
  Component { id: homePage; HomePage { island: dash.island } }
  Component { id: wallpapersPage; Wallpapers { bar: dash.bar; island: dash.island } }
  Component { id: systemPage; SystemPage { island: dash.island } }
  Component { id: focusPage; FocusPage { island: dash.island } }
  Component { id: assistantPage; AssistantPage { island: dash.island } }
}
