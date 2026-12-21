import QtQuick
import Quickshell.Widgets

ClippingRectangle {
  id: mark
  // Composite the artwork and lettering together before fading into the inbox.
  layer.enabled: visible
  opacity: .19
  color: "#080809"
  radius: 21
  Image {
    anchors.left: parent.left; width: parent.width * .54; height: parent.height
    source: "storm.png"; sourceClipRect: Qt.rect(127, 48, 385, 962)
    fillMode: Image.PreserveAspectCrop; smooth: true; mipmap: true
  }
  Rectangle {
    x: parent.width*.42; width: parent.width*.15; height: parent.height
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: "transparent" }
      GradientStop { position: .79; color: "#080809" }
    }
  }
  Row {
    x: parent.width*.54; height: parent.height; spacing: 4
    Repeater {
      model: [
        {chars:["A","S","U","R","A"],face:"Adwaita Sans",ink:"#f4e7da",size:16},
        {chars:["अ","सु","र"],face:"Noto Sans Devanagari",ink:"#e78c70",size:22},
        {chars:["阿","修","羅"],face:"Noto Sans CJK JP",ink:"#f4e7da",size:20}
      ]
      Column {
        id: column
        required property var modelData
        width: 30; anchors.verticalCenter: parent.verticalCenter
        Repeater {
          model: column.modelData.chars
          Text {
            required property string modelData
            width: column.width; height: 162/column.modelData.chars.length
            text: modelData; color: column.modelData.ink
            font.family: column.modelData.face; font.pixelSize: column.modelData.size
            font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
          }
        }
      }
    }
  }
}
