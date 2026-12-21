import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.Commons

Item {
  id: levels
  required property var island
  readonly property var strings: island.strings
  readonly property string display: island.panel.screen.name
  readonly property var sink: Pipewire.defaultAudioSink
  readonly property var mic: Pipewire.defaultAudioSource
  property int brightness: -1
  property int pending: -1
  PwObjectTracker { objects: [levels.sink, levels.mic].filter(o => !!o) }

  Process {
    id: reader
    command: ["omarchy", "brightness", "display", "--monitor", levels.display]
    running: true
    stdout: StdioCollector {
      onStreamFinished: {
        const raw = String(text).trim()
        if (/^\d{1,3}$/.test(raw) && !slider.pressed && !writer.running && levels.pending < 0)
          levels.brightness = Math.min(100, Number(raw))
      }
    }
  }
  function adjust(value) {
    brightness = Math.round(Math.min(100, Math.max(1, value)))
    pending = brightness
    if (!writeDelay.running && !writer.running) writeDelay.start()
  }
  Timer {
    id: writeDelay; interval: 55
    onTriggered: {
      if (levels.pending < 0 || writer.running) return
      writer.command = ["omarchy", "brightness", "display", "--no-osd", "--monitor", levels.display, levels.pending + "%"]
      levels.pending = -1
      writer.running = true
    }
  }
  Process {
    id: writer
    onExited: code => {
      if (levels.pending >= 0) writeDelay.restart()
      else if (code !== 0) reader.running = true
    }
  }
  IslandButton {
    anchors.horizontalCenter: parent.horizontalCenter
    chosen: true; glyph: "󰃠"; label: levels.strings.t("monitor")
    onInvoked: levels.island.launch("omarchy-shell shell toggle omarchy.monitor")
  }
  MouseArea {
    id: slider
    x: 4; width: parent.width - 8; y: 58; height: 190
    enabled: levels.brightness >= 0
    opacity: enabled ? 1 : .25
    cursorShape: Qt.PointingHandCursor
    function move(y) { levels.adjust(100 * (1 - (y - 9) / (height - 18))) }
    onPressed: mouse => move(mouse.y)
    onPositionChanged: mouse => { if (pressed) move(mouse.y) }
    onWheel: wheel => levels.adjust(levels.brightness + (wheel.angleDelta.y > 0 ? 3 : -3))
    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter
      y: 9; height: slider.height - 18; width: 4; radius: 2
      color: "#51382f"
      Rectangle {
        anchors.bottom: parent.bottom; width: parent.width
        height: parent.height * Math.max(0, levels.brightness) / 100
        radius: 2; color: "#ec9475"
      }
      Rectangle {
        width: 16; height: 16; radius: 8
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * (1 - Math.max(0, levels.brightness) / 100) - 8
        color: "#efa487"
      }
    }
  }

  component Dial: IslandButton {
    id: dial
    required property real amount
    required property bool muted
    signal changeLevel(real amount)
    radius: height / 2; glyphSize: 19
    ink: muted ? "#b58170" : "#f8e2d4"
    Canvas {
      anchors.fill: parent
      readonly property real level: dial.amount
      readonly property bool dimmed: dial.muted
      onLevelChanged: requestPaint()
      onDimmedChanged: requestPaint()
      onPaint: {
        const c = getContext("2d")
        c.reset()
        c.lineCap = "round"
        c.lineWidth = 3.6
        function arc(v, color) {
          c.beginPath()
          c.arc(width/2, height/2, width/2 - 7, Math.PI * .73, Math.PI * (.73 + 1.54 * Math.max(0,Math.min(1, v))))
          c.strokeStyle = color
          c.stroke()
        }
        arc(1, "#52413b")
        arc(level, dimmed ? "#826358" : "#ea997b")
      }
    }
    WheelHandler {
      onWheel: event => {
        dial.changeLevel(Math.max(0, Math.min(1, dial.amount + (event.angleDelta.y > 0 ? 0.04 : -0.04))))
        event.accepted = true
      }
    }
  }
  Dial {
    y: 249; anchors.horizontalCenter: parent.horizontalCenter
    readonly property var audio: levels.sink ? levels.sink.audio : null
    enabled: !!audio
    amount: audio ? audio.volume : 0
    muted: audio ? audio.muted : true
    glyph: muted ? "󰖁" : "󰕾"; label: levels.strings.t("volume")
    onInvoked: if (audio) audio.muted = !muted
    onChangeLevel: value => { if (audio) audio.volume = value }
  }
  Dial {
    y: 304; anchors.horizontalCenter: parent.horizontalCenter
    readonly property var audio: levels.mic ? levels.mic.audio : null
    enabled: UntypedInput.active ? UntypedInput.known : !!audio
    amount: UntypedInput.active ? UntypedInput.volume : (audio ? audio.volume : 0)
    muted: UntypedInput.active ? UntypedInput.muted : (audio ? audio.muted : true)
    glyph: muted ? "󰍭" : "󰍬"; label: levels.strings.t("mic")
    onInvoked: {
      if (UntypedInput.active) UntypedInput.setMuted(!muted)
      else if (audio) audio.muted = !muted
    }
    onChangeLevel: value => {
      if (UntypedInput.active) UntypedInput.setVolume(value)
      else if (audio) audio.volume = value
    }
  }
}
