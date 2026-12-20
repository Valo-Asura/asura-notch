import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  required property var owner
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    hasVisualContent: true
    labelVisible: false
    fixedWidth: root.barSize
    fixedHeight: root.barSize
    onPressed: function(mouseButton) {
      if (!root.bar) return
      if (mouseButton === Qt.LeftButton) root.owner.toggleAutoHide()
      else root.bar.run(mouseButton === Qt.MiddleButton ? "xdg-terminal-exec" : "omarchy-menu toggle root")
    }

    Image {
      anchors.centerIn: parent
      height: Style.space(23)
      width: height
      source: root.owner.skullAuto ? "active-crown.svg" : "crown.svg"
      sourceSize: Qt.size(84, 84)
      fillMode: Image.PreserveAspectFit
      smooth: true
      mipmap: true
      scale: button.pressScale
    }
  }
}
