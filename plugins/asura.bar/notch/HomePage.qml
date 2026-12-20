import QtQuick
import qs.Commons

Item {
  id: dash
  required property var island
  readonly property var bar: island.bar
  readonly property var labels: island.strings
  readonly property var idle: bar.shell ? bar.shell.firstPartyServiceFor("omarchy.idle") : null
  readonly property var night: bar.shell ? bar.shell.firstPartyServiceFor("omarchy.nightlight") : null
  implicitWidth: 926; implicitHeight: 372

  IslandPlayer { x: 0; y: 6; width: 217; height: 350; island: dash.island }
  Rectangle {
    x: 226; y: 6; width: 273; height: 62; radius: 18
    color: "#151517"; border.color: "#2d2c2a"; border.width: 4
    Row {
      anchors.centerIn: parent; spacing: 5.5
      IslandButton {
        chosen: dash.night && dash.night.enabled
        glyph: chosen ? "󰖔" : "󰃟"; label: dash.labels.t("night")
        onInvoked: if (dash.night) dash.night.setNightlight(!dash.night.enabled)
      }
      IslandButton {
        chosen: dash.bar.dndActive
        glyph: "󰂛"; label: dash.labels.t("silent")
        onInvoked: if (dash.bar.notificationService) dash.bar.notificationService.setDoNotDisturb(!dash.bar.dndActive)
      }
      IslandButton {
        glyph: "󰻂"; label: dash.labels.t("record")
        onInvoked: dash.island.launch("omarchy-menu toggle trigger.capture.screenrecord")
      }
      IslandButton {
        glyph: "󰀠"; label: dash.labels.t("reminder")
        onInvoked: dash.island.launch("omarchy-reminder -i")
      }
      IslandButton {
        chosen: dash.idle && dash.idle.stayAwake
        glyph: "󰅶"; label: dash.labels.t("caffeine")
        onInvoked: if (dash.idle) dash.idle.setIdleEnabled(dash.idle.stayAwake)
      }
    }
  }
  IslandCalendar { x: 226; y: 77; width: 273; height: 279; strings: dash.labels }
  IslandInbox { x: 507; y: 6; width: 275; height: 350; island: dash.island }
  IslandLevels { x: 790; y: 6; width: 48; height: 350; island: dash.island }
}
