import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs.Commons
import qs.Ui

Rectangle {
  id: playerCard
  required property var island
  readonly property var strings: island.strings
  readonly property var media: island.bar.islandMedia
  readonly property var player: media ? media.activePlayer : null
  readonly property bool playing: !!player && player.isPlaying
  readonly property string art: player ? String(player.trackArtUrl || "").slice(0, 2048) : ""
  readonly property string wallpaper: "file://" + island.bar.stateHome + "/omarchy/current/background"
  readonly property string cover: /^(file:\/\/\/|image:\/\/qsimage\/)/.test(art) ? art : wallpaper
  readonly property real lengthSec: player && player.lengthSupported ? Math.max(0, player.length) : 0
  property real seconds: 0
  readonly property bool seekable: !!player && player.canSeek && lengthSec > 0
  readonly property real fraction: lengthSec > 0 ? Math.min(1, seconds / lengthSec) : 0
  radius: 20; color: "#bf694d"

  function refresh() { seconds = player && player.positionSupported ? Math.max(0, player.position) : 0 }
  function timeLabel(v) {
    const s = Math.max(0, Math.floor(v || 0))
    return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
  }
  function launchMusic() { island.launch("omarchy-launch-or-focus-tui cliamp") }
  function toggle() {
    if (player) media.runAction("playPause", false, "")
    else launchMusic()
  }
  onPlayerChanged: refresh()
  onPlayingChanged: refresh()
  Component.onCompleted: refresh()
  Timer {
    running: playerCard.playing && playerCard.visible && playerCard.lengthSec > 0
    interval: 650; repeat: true; onTriggered: playerCard.refresh()
  }
  Connections {
    target: playerCard.player
    function onPositionChanged() { playerCard.refresh() }
    function onTrackTitleChanged() { playerCard.refresh() }
  }
  ClippingRectangle {
    anchors.fill: parent; anchors.margins: 4; radius: 16
    color: "#332620"
    SizedImage {
      id: backdrop
      anchors.fill: parent
      visible: false
      crop: true; url: playerCard.cover
    }
    MultiEffect {
      source: backdrop
      anchors.fill: parent
      blurEnabled: true; blur: 1; blurMax: 46
      autoPaddingEnabled: false; saturation: .25
      opacity: .52
    }
    Rectangle {
      anchors.fill: parent
      gradient: Gradient {
        GradientStop { position: 0; color: "#64432016" }
        GradientStop { position: .54; color: "#80401b0f" }
        GradientStop { position: 1; color: "#e3171314" }
      }
    }
  }
  ClippingRectangle {
    id: disc
    anchors.horizontalCenter: parent.horizontalCenter; y: 41
    width: 130; height: 130; radius: 65; color: "#342b27"
    SizedImage {
      id: album
      anchors.fill: parent; crop: true; cache: false
      url: playerCard.cover
    }
    IslandText {
      anchors.centerIn: parent
      font.family: Style.font.family; font.pixelSize: 44
      text: "󰝚"; visible: album.status !== Image.Ready
    }
    TapHandler { onTapped: playerCard.toggle() }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
  }
  Canvas {
    id: dial
    width: 180; height: 100
    anchors.horizontalCenter: parent.horizontalCenter; y: 16
    readonly property real progress: playerCard.fraction
    readonly property bool idle: !playerCard.player || !playerCard.lengthSec
    onProgressChanged: requestPaint()
    onIdleChanged: requestPaint()
    onPaint: {
      const c = getContext("2d")
      c.reset()
      c.lineCap = "round"
      c.lineWidth = 6
      c.beginPath()
      c.arc(90, 90, 81, Math.PI, 2 * Math.PI)
      c.strokeStyle = "#6d615d"
      c.stroke()
      // A static waveform denotes the idle player, never a fabricated time.
      const fill = idle ? 1 : progress
      c.beginPath()
      for (let i = 0; i <= Math.round(260 * fill); ++i) {
        const p = i / 260
        const a = (1 + p) * Math.PI
        const r = 81 + 3.5 * Math.sin(28 * Math.PI * p)
        const px = 90 + r * Math.cos(a), py = 90 + r * Math.sin(a)
        if (i === 0) c.moveTo(px, py)
        else c.lineTo(px, py)
      }
      c.strokeStyle = idle ? "#d98262" : "#f09a78"
      c.stroke()
    }
    MouseArea {
      anchors.fill: parent
      enabled: playerCard.seekable
      function containsArc(x, y) { return Math.abs(Math.hypot(x-90, y-90) - 81) < 12 }
      function seek(x,y) {
        if (!playerCard.seekable) return
        const pos = Math.atan2(Math.max(0,90-y), 90-x) / Math.PI
        playerCard.player.position = pos * playerCard.lengthSec
        playerCard.seconds = pos * playerCard.lengthSec
      }
      hoverEnabled: true
      cursorShape: containsArc(mouseX, mouseY) ? Qt.PointingHandCursor : Qt.ArrowCursor
      onPressed: mouse => { mouse.accepted = containsArc(mouse.x, mouse.y); if (mouse.accepted) seek(mouse.x, mouse.y) }
      onReleased: mouse => seek(mouse.x, mouse.y)
    }
  }
  IslandText {
    x: 12; y: 183; width: parent.width - 24; height: 23
    font.pixelSize: 17; font.bold: true
    text: playerCard.player ? String(playerCard.player.trackTitle || playerCard.player.identity || "").slice(0, 240) : playerCard.strings.t("music")
  }
  IslandText {
    x: 12; y: 206; width: parent.width - 24; height: 21; color: "#ddc9ba"
    text: playerCard.player ? String(playerCard.player.trackArtist || playerCard.player.identity || "").slice(0, 240) : playerCard.strings.t("idleTrack")
  }
  Row {
    anchors.horizontalCenter: parent.horizontalCenter; y: 254; spacing: 3
    IslandButton {
      width: 32; flat: true; glyph: "󰎆"; glyphSize: 21; label: playerCard.strings.t("music")
      onInvoked: {
        if (playerCard.media && playerCard.media.sourcePlayers.length > 1) {
          const sources = playerCard.media.sourcePlayers
          const next = (sources.indexOf(playerCard.player) + 1) % sources.length
          playerCard.media.selectPlayer(playerCard.media.playerKey(sources[next]))
        }
        else if (playerCard.player && playerCard.player.canRaise) { playerCard.player.raise(); playerCard.island.close() }
        else playerCard.launchMusic()
      }
    }
    IslandButton {
      width: 34; flat: true; glyph: "󰒮"; label: playerCard.strings.t("previous")
      enabled: !!playerCard.player && playerCard.player.canGoPrevious
      onInvoked: playerCard.media.runAction("previous", false, "")
    }
    IslandButton {
      chosen: true; glyph: playerCard.playing ? "󰏤" : "󰐊"; glyphSize: 26
      label: playerCard.strings.t("playPause")
      onInvoked: playerCard.toggle()
    }
    IslandButton {
      width: 34; flat: true; glyph: "󰒭"; label: playerCard.strings.t("next")
      enabled: !!playerCard.player && playerCard.player.canGoNext
      onInvoked: playerCard.media.runAction("next", false, "")
    }
    IslandButton {
      width: 32; flat: true; glyph: "󰒟"; glyphSize: 20; label: playerCard.strings.t("shuffle")
      enabled: !!playerCard.player && playerCard.player.shuffleSupported
      ink: enabled && playerCard.player && playerCard.player.shuffle ? accent : "#f4e4d6"
      onInvoked: if (playerCard.player) playerCard.player.shuffle = !playerCard.player.shuffle
    }
  }
  IslandText {
    anchors.horizontalCenter: parent.horizontalCenter; y: 313; height: 20
    color: "#ead2be"; font.pixelSize: 12
    text: playerCard.lengthSec > 0 ? playerCard.timeLabel(playerCard.seconds) + " / " + playerCard.timeLabel(playerCard.lengthSec) : (playerCard.player ? playerCard.player.identity : playerCard.strings.t("openMusic"))
  }
}
