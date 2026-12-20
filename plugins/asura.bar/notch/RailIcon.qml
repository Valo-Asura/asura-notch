import QtQuick
import Quickshell.Widgets
import qs.Commons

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
  ClippingRectangle {
    anchors.fill: parent; anchors.margins: button.chosen ? 3 : 1; radius: 15
    color: "#171719"
    Image {
      anchors.centerIn: parent
      width: button.icon.endsWith("svg") ? 32 : parent.width; height: width
      source: button.icon
      sourceClipRect: button.icon==="butterfly.png" ? Qt.rect(0,0,590,590) : button.icon==="flame.png" ? Qt.rect(0,112,403,414) : Qt.rect(0,0,0,0)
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
