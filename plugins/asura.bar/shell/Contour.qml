import QtQuick
import qs.Commons

// One uninterrupted contour: continuous top bezel strip with silky S-curves
// into both wings and the center notch. Opening the dashboard smoothly
// turns the notch shoulder tangent vertical so it meets the body without a kink.
Canvas {
  id: curve
  required property real leftEnd
  required property real rightStart
  required property real centerSpan
  required property real lip
  required property real bend
  onBendChanged: requestPaint()
  required property color fill
  required property color edge
  onLeftEndChanged: requestPaint()
  onRightStartChanged: requestPaint()
  onCenterSpanChanged: requestPaint()
  onWidthChanged: requestPaint()
  onHeightChanged: requestPaint()
  onLipChanged: requestPaint()
  onFillChanged: requestPaint()
  onEdgeChanged: requestPaint()
  onVisibleChanged: if (visible) requestPaint()
  onPaint: {
    const c = getContext("2d")
    c.reset()
    const b = edge.a > 0 ? height - 1 : height
    const l = (width - centerSpan) / 2
    function valley(x1, x2, leftSide) {
      const dx = x2 - x1
      if (dx < 2) return
      const r = Math.min(Style.space(32), dx / 2)
      const y = b - (b - lip) * Math.min(1, dx / Style.space(48))
      c.lineTo(x1, b)
      // Closed: flat tangent at the notch base. Open: vertical tangent, so the
      // shoulder runs smoothly into the popup side without a kink.
      const flat = r * 0.52 * (1 - curve.bend)
      const drop = (b - y) * 0.52 * curve.bend
      c.bezierCurveTo(x1 + (leftSide ? r * 0.52 : flat), leftSide ? b : b - drop, x1 + r * 0.48, y, x1 + r, y)
      c.lineTo(x2 - r, y)
      c.bezierCurveTo(x2 - r * 0.48, y, x2 - (leftSide ? flat : r * 0.52), leftSide ? b - drop : b, x2, b)
    }
    c.beginPath()
    c.moveTo(-2, b)
    valley(leftEnd, l, true)
    valley(width - l, rightStart, false)
    c.lineTo(width + 2, b)
    c.lineTo(width + 2, -2)
    c.lineTo(-2, -2)
    c.closePath()
    c.fillStyle = fill
    c.fill()
    if (edge.a > 0) {
      c.lineWidth = Style.spaceReal(1.6)
      c.strokeStyle = edge
      c.stroke()
    }
  }
}
