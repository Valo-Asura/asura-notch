import QtQuick
import qs.Commons

Rectangle {
  id: btn
  property string glyph: ""
  required property string title
  property bool selected: false
  signal invoked()
  implicitWidth: Math.ceil(row.implicitWidth) + 26
  implicitHeight: 34
  radius: 12
  opacity: enabled ? 1 : .45
  color: selected ? (hover.hovered ? "#ffb495" : "#ee9778") : hover.hovered ? "#413732" : "#29282a"
  scale: tap.pressed ? .97 : 1
  Behavior on color { ColorAnimation { duration: 105 } }
  Row {
    id: row
    anchors.centerIn: parent; spacing: 7
    IslandText {
      visible: btn.glyph !== ""
      anchors.verticalCenter: parent.verticalCenter
      font.family: Style.font.family; font.pixelSize: 18; text: btn.glyph
      color: btn.selected ? "#412118" : "#f4dece"
    }
    IslandText {
      visible: btn.title !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: btn.title; font.pixelSize: 13; font.bold: true
      color: btn.selected ? "#412118" : "#f4dece"
    }
  }
  Accessible.name: title
  Accessible.role: Accessible.Button
  Accessible.onPressAction: if (enabled) invoked()
  HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
  TapHandler { id: tap; onTapped: btn.invoked() }
}
