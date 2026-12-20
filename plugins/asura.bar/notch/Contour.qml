import QtQuick
import qs.Commons

// One uninterrupted stroke. Both valleys flatten gracefully if the tray grows.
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
    const b = height - 1
    const l = (width - centerSpan) / 2
    function valley(x1, x2, leftSide) {
      const dx = x2 - x1
      if (dx < 2) return
      const r = Math.min(Style.space(39), dx / 2)
      const y = b - (b - lip) * Math.min(1, dx / Style.space(56))
      c.lineTo(x1, b)
      const dip = curve.bend
      c.bezierCurveTo(x1 + r * .55 * (leftSide ? 1 : 1 - dip), b, x1 + r * .45, y, x1 + r, y)
      c.lineTo(x2 - r, y)
      c.bezierCurveTo(x2 - r * .45, y, x2 - r * .55 * (leftSide ? 1 - dip : 1), b, x2, b)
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
    c.lineWidth = Style.spaceReal(1.6)
    c.strokeStyle = edge
    c.stroke()
  }
}
