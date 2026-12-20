import QtQuick

Rectangle {
  id: button
  required property string icon
  required property string label
  required property bool chosen
  property bool alert: false
  signal invoked()
  width: 48; height: 48; radius: 17
  color: chosen ? "#ed9070" : hover.hovered ? "#56413a" : "#2b292b"
  scale: tap.pressed ? .94 : 1
  Behavior on color { ColorAnimation { duration: 140 } }
  Rectangle {
    anchors.fill: parent; anchors.margins: button.chosen ? 2 : 1; radius: 15
    color: button.chosen ? "#422c27" : "#19191b"
    Image {
      anchors.centerIn: parent
      width: 31; height: 31
      source: button.icon
      sourceSize: Qt.size(96,96)
      opacity: button.chosen || hover.hovered ? 1 : .82
      fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true
    }
  }
  Rectangle {
    x: 37; y: -1; width: 12; height: 12; radius: 6; color: "#ff8a62"
    visible: button.alert; border.width: 2; border.color: "#171719"
  }
  Accessible.name: label
  Accessible.role: Accessible.Button
  Accessible.onPressAction: invoked()
  HoverHandler {id: hover; cursorShape: Qt.PointingHandCursor}
  TapHandler {id: tap; onTapped: button.invoked()}
}
