import QtQuick
import qs.Commons

Rectangle {
  id: key
  required property string glyph
  required property string label
  property bool chosen: false
  property bool flat: false
  property int glyphSize: 24
  property color ink: "#f4e4d6"
  property color accent: "#ee9778"
  property color surface: "#252426"
  signal invoked()
  implicitWidth: 47
  implicitHeight: 47
  radius: Math.min(15, height * .36)
  color: chosen ? (hover.hovered ? "#ffb094" : accent) : (hover.hovered && enabled ? "#433b37" : flat ? "transparent" : surface)
  opacity: enabled ? 1 : .4
  scale: tap.pressed ? .94 : 1
  Behavior on scale { NumberAnimation { duration: Style.duration(100); easing.type: Easing.OutCubic } }
  Behavior on color { ColorAnimation { duration: Style.duration(125) } }
  Text {
    anchors.centerIn: parent
    textFormat: Text.PlainText
    text: key.glyph
    color: key.chosen ? "#492519" : key.ink
    font.family: Style.font.family
    font.pixelSize: key.glyphSize
  }
  Accessible.role: Accessible.Button
  Accessible.name: label
  Accessible.onPressAction: if (enabled) invoked()
  HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
  TapHandler { id: tap; onTapped: key.invoked() }
}
