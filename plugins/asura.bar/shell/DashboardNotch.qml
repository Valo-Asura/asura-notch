import QtQuick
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
  readonly property bool browsing: opened && (tab===1 || tab===3)
  readonly property int designHeight: 372
  readonly property bool safe: supported && panel.visible && !panel.underFullscreen &&
    !bar.barHidden && !bar.sessionLocked && !panel.dragActive &&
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
  readonly property real targetHeight: bodyHeight + lip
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

      // The strip paints both flared shoulders with the same animated width.
      // Continue its outline straight down into the body without a shoulder
      // bite, and soften only the two lower corners.
      Rectangle {
        width: parent.width
        height: host.height
        color: host.bar.contourFill
        opacity: Math.min(1, host.phase * 5)
      }
      Canvas {
        id: shape
        // Spare room so side and bottom strokes are not half clipped.
        readonly property int pad: Math.ceil(Style.spaceReal(1.6))
        x: -pad
        width: parent.width + 2 * pad
        height: parent.height + pad
        opacity: Math.min(1, host.phase * 5)
        readonly property real radius: Math.min(Style.spaceReal(36) * host.phase,
          Math.max(0, (parent.height - join) / 2), parent.width / 2)
        readonly property real join: host.height - 1
        readonly property color fill: host.bar.contourFill
        readonly property color edge: host.bar.contourEdge
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onRadiusChanged: requestPaint()
        onJoinChanged: requestPaint()
        onFillChanged: requestPaint()
        onEdgeChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
          const c = getContext("2d")
          c.reset()
          c.translate(shape.pad, 0)
          const w = width - 2 * shape.pad
          const h = height - shape.pad
          const r = radius
          function trace() {
            c.moveTo(0, shape.join)
            c.lineTo(0, h - r)
            c.quadraticCurveTo(0, h, r, h)
            c.lineTo(w - r, h)
            c.quadraticCurveTo(w, h, w, h - r)
            c.lineTo(w, shape.join)
          }
          c.beginPath()
          trace()
          c.fillStyle = shape.fill
          c.fill()
          c.beginPath()
          trace()
          c.lineWidth = Style.spaceReal(1.6)
          c.strokeStyle = shape.edge
          c.lineCap = "round"
          c.lineJoin = "round"
          c.stroke()
        }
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
          y: 0
          transformOrigin: Item.Top
          scale: host.span / 926
          sourceComponent: Dashboard { island: host }
        }
      }
    }
  }
}
