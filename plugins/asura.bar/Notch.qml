import QtQuick
import qs.Commons

Canvas {
  required property color fillColor
  required property color edgeColor
  onFillColorChanged: requestPaint()
  onEdgeColorChanged: requestPaint()
  onWidthChanged: requestPaint()
  onHeightChanged: requestPaint()
  onVisibleChanged: if (visible) requestPaint()

  onPaint: {
    const ctx = getContext("2d")
    ctx.reset()
    const stroke = Style.spaceReal(1.4)
    const h = height - stroke / 2
    const r = Math.min(h * 0.48, width / 5)
    const b = h - r
    ctx.beginPath()
    ctx.moveTo(0, -stroke)
    ctx.bezierCurveTo(r * 0.64, -stroke, r, r * 0.36, r, r)
    ctx.lineTo(r, b)
    ctx.quadraticCurveTo(r, h, r + b, h)
    ctx.lineTo(width - r - b, h)
    ctx.quadraticCurveTo(width - r, h, width - r, b)
    ctx.lineTo(width - r, r)
    ctx.bezierCurveTo(width - r, r * 0.36, width - r * 0.64, -stroke, width, -stroke)
    ctx.fillStyle = fillColor
    ctx.fill()
    ctx.lineWidth = stroke
    ctx.strokeStyle = edgeColor
    ctx.stroke()
  }
}
