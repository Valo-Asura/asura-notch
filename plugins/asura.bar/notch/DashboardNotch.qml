import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.Commons

// The bar keeps its original window and exclusion zone. Only the changing
// silhouette accepts input on this second, non-focusable surface.
Item {
  id: host
  required property var bar
  required property var panel
  required property var strings
  required property bool supported
  required property real restSpan
  required property real sideRoom
  property bool opened: false
  property int tab: 0
  readonly property bool browsing: opened && tab===1
  readonly property int designHeight: tab===1 ? Math.max(372,Math.min(666,Math.floor((panel.screen.height-65)*926/span))) : 372
  readonly property bool safe: supported && panel.visible && !panel.underFullscreen &&
    !bar.barHidden && !bar.sessionLocked && !bar.controlCenterOpen && !panel.dragActive &&
    !bar.consoleShown && !bar.barDragSource
  // Keep the tray clear of the flared shoulders. On smaller displays
  // allow the side groups to fade while the dashboard is open.
  readonly property int span: Math.max(1, Math.min(Style.space(842), panel.width - Style.space(96),
    Math.max(Style.space(680), panel.width - 2 * Math.ceil(sideRoom)),
    Math.floor((panel.screen.height - 80) * 926 / 372)))
  readonly property real sideOpacity: span + 2 * sideRoom > panel.width + 1 ? Math.max(0, 1 - phase * 2) : 1
  readonly property int bodyHeight: Math.round(span * designHeight / 926)
  readonly property int lip: bar.contourLip
  readonly property real shoulder: Style.space(39)
  property real targetHeight: bodyHeight + lip
  Behavior on targetHeight { enabled: host.opened && host.phase===1; NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
  property real phase: 0
  readonly property real currentSpan: restSpan + (span - restSpan) * phase

  function close() {
    opened = false
    if (bar) bar.releasePopout(host)
  }
  function launch(cmd) {
    close()
    bar.run(cmd)
  }
  onSafeChanged: if (!safe && opened) close()
  Component.onDestruction: if (bar && bar.activePopout === host) bar.releasePopout(host)
  HoverHandler { id: trigger; blocking: false }
  Timer {
    interval: 190
    running: host.safe && host.panel.margins.top === 0 && trigger.hovered &&
             !host.opened && !host.bar.activePopout && host.phase === 0
    onTriggered: {
      host.bar.requestPopout(host)
      host.opened = true
    }
  }
  Timer {
    interval: 165
    running: host.opened && !trigger.hovered && !inside.hovered && !press.active
    onTriggered: host.close()
  }
  onOpenedChanged: {
    if (opened) tab=0
    motion.stop()
    motion.from = phase
    motion.to = opened ? 1 : 0
    motion.duration = Style.duration(opened ? 255 : 170)
    motion.start()
  }
  NumberAnimation {
    id: motion
    target: host
    property: "phase"
    easing.type: Easing.OutCubic
  }

  PanelWindow {
    id: popup
    screen: host.panel.screen
    visible: host.supported && !host.bar.sessionLocked && !host.bar.barHidden &&
             !host.panel.underFullscreen && (host.opened || host.phase > 0)
    color: "transparent"
    surfaceFormat.opaque: false
    anchors.top: true
    implicitWidth: Math.max(host.span, Math.ceil(host.restSpan)) + 2 * host.shoulder
    implicitHeight: host.targetHeight + 2
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "asura-notch"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: host.browsing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region { item: hit }

    Item {
      id: hit
      anchors.horizontalCenter: parent.horizontalCenter
      width: host.currentSpan
      height: host.height - 1 + (host.targetHeight - host.height + 1) * host.phase
      HoverHandler { id: inside; blocking: false }
      PointHandler { id: press }

      // The strip paints both shoulders with the same animated width.
      // Continue its outline below the strip without painting over the tray.
      Shape {
        id: shape
        anchors.fill: parent
        opacity: Math.min(1, host.phase * 5)
        preferredRendererType: Shape.CurveRenderer
        readonly property real radius: Style.space(36) * host.phase
        readonly property real join: host.height - 1
        ShapePath {
          strokeColor: host.bar.contourEdge
          strokeWidth: Style.spaceReal(1.6)
          fillColor: host.bar.contourFill
          startX: 0
          startY: shape.join
          PathLine { x: 0; y: shape.height - shape.radius }
          PathQuad { controlX: 0; controlY: shape.height; x: shape.radius; y: shape.height }
          PathLine { x: shape.width - shape.radius; y: shape.height }
          PathQuad { controlX: shape.width; controlY: shape.height; x: shape.width; y: shape.height - shape.radius }
          PathLine { x: shape.width; y: shape.join }
        }
      }
      Rectangle {
        width: parent.width
        height: shape.join + 1
        color: host.bar.contourFill
        opacity: Math.min(1, host.phase * 5)
      }
      Item {
        y: host.lip
        width: parent.width
        height: Math.max(0, parent.height - y - 1)
        clip: true
        enabled: host.opened && host.phase > .85
        opacity: Math.max(0, (host.phase - .62) / .38)
        Loader {
          active: host.opened || host.phase > 0
          anchors.horizontalCenter: parent.horizontalCenter
          y: host.tab===1 ? 0 : (parent.height - height*scale)/2
          transformOrigin: Item.Top
          scale: host.span / 926 * (.96 + .04 * host.phase)
          sourceComponent: Dashboard { island: host }
        }
      }
    }
  }
}
