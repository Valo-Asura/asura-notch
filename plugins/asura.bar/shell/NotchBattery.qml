import QtQuick
import Quickshell.Services.UPower
import qs.Commons

// Compact circular battery indicator tucked beside the notch's left shoulder.
// Charging: green ring shows bolt for 3 s on plug-in, then constant percentage.
// On battery: orange (>= 30%) or red (< 30%) ring with percentage only.
Rectangle {
  id: host
  required property string fontFamily
  required property color fillColor
  required property real notchLeft
  required property real barHeight
  required property real leftEnd
  required property real phase
  required property bool sculpted
  property var onActivate: null

  readonly property var device: UPower.displayDevice
  readonly property bool hasBattery: !!(device && device.isPresent)
  // omarchy-battery-status truncates fractional percentages in the popup.
  // Guard against floating point values like 28.999999999999996.
  readonly property real fraction: hasBattery ? Math.max(0, Math.min(1, Number(device.percentage || 0))) : 0
  readonly property int percent: Math.floor(fraction * 100 + 1e-6)
  // Match asura.power: AC with pending-charge/threshold counts as plugged in/charging.
  readonly property bool charging: hasBattery && !UPower.onBattery && device.state !== UPowerDeviceState.Discharging
  readonly property bool lowBattery: !charging && percent < 30

  readonly property color accentColor: charging ? "#4fe26e" : (lowBattery ? "#ff453a" : "#ff9500")
  readonly property color trackColor: charging ? "#636367" : (lowBattery ? "#57211d" : "#593818")
  readonly property real gapRoom: notchLeft - leftEnd
  readonly property real edgeOffset: Style.space(21)
  readonly property real requiredGap: edgeOffset + width + Style.space(36)
  // The dashboard fade must not send the power panel back to the right.
  readonly property bool fits: hasBattery && sculpted && gapRoom >= requiredGap

  property bool showBolt: false
  property real shownPercent: percent
  Behavior on shownPercent { NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic } }

  function triggerBoltIntro() {
    showBolt = true
    boltTimer.restart()
  }

  onChargingChanged: {
    if (charging) triggerBoltIntro()
    else {
      showBolt = false
      boltTimer.stop()
    }
  }

  Component.onCompleted: {
    if (charging) triggerBoltIntro()
  }

  Timer {
    id: boltTimer
    interval: 3000
    repeat: false
    onTriggered: host.showBolt = false
  }

  z: 4
  width: Style.space(26)
  height: width
  radius: width / 2
  x: notchLeft - edgeOffset - width
  y: Math.max(0, Math.round((barHeight - height) / 2))
  color: hoverHandler.hovered ? "#1e1e22" : fillColor
  opacity: Math.max(0, 1 - phase * 4)
  visible: fits && opacity > 0
  enabled: visible && phase === 0
  scale: tapHandler.pressed ? 0.92 : 1

  Behavior on color { ColorAnimation { duration: Style.duration(120) } }
  Behavior on scale { NumberAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic } }

  // Progress track + rounded clockwise arc starting at 12 o'clock.
  Canvas {
    id: ring
    anchors.fill: parent
    antialiasing: true
    readonly property real pct: host.shownPercent
    readonly property color fg: host.accentColor
    readonly property color bg: host.trackColor
    onPctChanged: requestPaint()
    onFgChanged: requestPaint()
    onBgChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onVisibleChanged: if (visible) requestPaint()

    onPaint: {
      const c = getContext("2d")
      c.reset()
      const cx = width / 2
      const cy = height / 2
      const sw = Style.spaceReal(2.3)
      const r = Math.min(cx, cy) - sw * 0.5 - Style.spaceReal(1.2)
      if (r <= 1) return

      c.lineWidth = sw
      c.strokeStyle = bg
      c.beginPath()
      c.arc(cx, cy, r, 0, Math.PI * 2)
      c.stroke()

      if (pct > 0) {
        const start = -Math.PI / 2
        const end = start + Math.PI * 2 * Math.max(0, Math.min(100, pct)) / 100
        c.lineCap = "round"
        c.strokeStyle = fg
        c.beginPath()
        c.arc(cx, cy, r, start, end, false)
        c.stroke()
      }
    }
  }

  // Charging bolt phase: bold centered rounded lightning bolt.
  Canvas {
    id: fullBolt
    anchors.centerIn: parent
    width: Style.space(14)
    height: Style.space(14)
    antialiasing: true
    opacity: host.charging && host.showBolt ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(360); easing.type: Easing.OutCubic } }

    readonly property color fg: host.accentColor
    onFgChanged: requestPaint()
    onWidthChanged: requestPaint()
    onVisibleChanged: if (visible) requestPaint()

    onPaint: {
      const c = getContext("2d")
      c.reset()
      c.scale(width / 24, height / 24)
      c.fillStyle = fg
      c.strokeStyle = fg
      c.lineWidth = 1.9
      c.lineJoin = "round"
      c.lineCap = "round"
      c.beginPath()
      c.moveTo(13.2, 2.8)
      c.lineTo(5.6, 13.6)
      c.lineTo(11.6, 13.6)
      c.lineTo(10.8, 21.2)
      c.lineTo(18.4, 10.4)
      c.lineTo(12.4, 10.4)
      c.closePath()
      c.fill()
      c.stroke()
    }
  }

  // Number phase (charging alternate) or discharging state (orange >= 30, red < 30).
  Text {
    id: batteryNumber
    anchors.centerIn: parent
    text: String(host.percent)
    color: host.accentColor
    font.family: host.fontFamily
    font.weight: Font.Bold
    font.pixelSize: Math.round(host.percent >= 100 ? Style.spaceReal(8.2) : Style.spaceReal(10.0))
    textFormat: Text.PlainText
    opacity: !(host.charging && host.showBolt) ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(360); easing.type: Easing.OutCubic } }
  }

  Accessible.role: Accessible.Button
  Accessible.name: charging ? ("Battery charging " + percent + "%") : ("Battery " + percent + "%")
  Accessible.onPressAction: if (host.onActivate) host.onActivate()
  HoverHandler { id: hoverHandler; cursorShape: Qt.PointingHandCursor }
  TapHandler { id: tapHandler; onTapped: if (host.onActivate) host.onActivate() }
}
