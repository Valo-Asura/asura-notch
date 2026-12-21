import QtQuick
import qs.Commons
import "FocusLogic.js" as Logic

Rectangle {
  id: card
  required property var store
  property bool customizing: false
  property bool invalid: false
  readonly property color accent: store.phase===0 ? "#f29975" : "#91c8bc"
  radius: 22; color: "#1d1b1d"
  border.width: 2; border.color: store.phase===0 ? "#9e5c47" : "#508a7f"
  function customize() {
    invalid=false
    focusTime.value=Logic.clock(store.lengths[0])
    restTime.value=Logic.clock(store.lengths[1])
    longTime.value=Logic.clock(store.lengths[2])
    customizing=true
    focusTime.activate()
  }
  function apply() {
    const values=[focusTime,restTime,longTime].map(f=>Logic.duration(f.value))
    invalid=!store.configure(values)
    customizing=invalid
  }
  Item {
    anchors.fill: parent
    visible: !card.customizing
    Rectangle {
      x: 11; y: 11; width: parent.width-22; height: 36; radius: 12; color: "#302a29"
      Rectangle { x: 11; y: 15; width: 7; height: 7; radius: 4; color: card.accent }
      IslandText {
        x: 25; width: parent.width-57; anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignLeft; font.pixelSize: 13
        text: card.store.selectedTitle || "Custom timer"
      }
      IslandText {
        x: parent.width-29; width: 22; anchors.verticalCenter: parent.verticalCenter
        font.family: Style.font.family; font.pixelSize: 17; text: "󰒓"; color: card.accent
      }
      HoverHandler { cursorShape: Qt.PointingHandCursor }
      TapHandler { onTapped: card.customize() }
    }
    Item {
      x: (parent.width-width)/2; y: 55; width: 172; height: 172
      Canvas {
        id: dial
        anchors.fill: parent
        readonly property real portion: 1-card.store.remaining/card.store.lengths[card.store.phase]
        readonly property color ink: card.accent
        onPortionChanged: requestPaint()
        onInkChanged: requestPaint()
        onPaint: {
          const c=getContext("2d")
          c.reset()
          const a=-Math.PI/2, b=a+Math.PI*2*Math.max(.009, Math.min(1,portion))
          function arc(end,stroke,weight) {
            c.beginPath(); c.lineWidth=weight; c.lineCap="round"
            c.strokeStyle=stroke; c.arc(86,86,74,a,end); c.stroke()
          }
          arc(a+2*Math.PI,card.store.phase===0 ? "#493430" : "#314441",12)
          c.shadowColor=ink; c.shadowBlur=7
          arc(b,ink,12)
        }
      }
      IslandText {
        anchors.horizontalCenter: parent.horizontalCenter; y: 56
        font.family: "monospace"; font.pixelSize: card.store.remaining>=6000 ? 30 : 35; font.bold: true
        text: Logic.clock(card.store.remaining)
      }
      IslandText {
        anchors.horizontalCenter: parent.horizontalCenter; y: 104
        font.pixelSize: 11; font.letterSpacing: 1.6; color: card.accent
        text: card.store.started && !card.store.running ? "PAUSED" : card.store.mode.toUpperCase()
      }
      HoverHandler { cursorShape: Qt.PointingHandCursor }
      TapHandler { onTapped: card.customize() }
    }
    Row {
      anchors.horizontalCenter: parent.horizontalCenter; y: 231; spacing: 11
      IslandButton {
        width: 35; height: 35; y: 6; radius: 18; glyphSize: 19
        glyph: "󰑓"; label: "Reset timer"; onInvoked: card.store.reset()
      }
      IslandButton {
        chosen: true; accent: card.accent; glyph: card.store.running ? "󰏤" : "󰐊"
        label: card.store.running ? "Pause timer" : "Start timer"
        onInvoked: card.store.toggle()
      }
      IslandButton {
        width: 35; height: 35; y: 6; radius: 18; glyphSize: 19
        glyph: "󰒭"; label: "Skip interval"; onInvoked: card.store.advance(false)
      }
    }
    IslandText {
      width: parent.width; y: 291; color: "#c5b7af"; font.pixelSize: 13
      text: card.store.rounds + (card.store.rounds===1 ? " round done" : " rounds done")
    }
    Row {
      y: 317; anchors.horizontalCenter: parent.horizontalCenter; spacing: 7
      Repeater {
        model: 4
        Rectangle {
          required property int index
          width: 9; height: 9; radius: 5
          color: index < (card.store.rounds % 4 || (card.store.phase===2 ? 4 : 0)) ? card.accent : "#53423e"
        }
      }
    }
  }
  Item {
    anchors.fill: parent; visible: card.customizing
    IslandText { y: 20; width: parent.width; text: "Timer settings"; font.pixelSize: 17; font.bold: true }
    IslandText { y: 47; width: parent.width; text: "Minutes or MM:SS"; font.pixelSize: 12; color: "#ccb8af" }
    component DurationField: FocusField {
      x: 114; width: 85; limit: 6; hint: "MM:SS"; onAccepted: card.apply()
    }
    Column {
      x: 16; y: 82; spacing: 15
      Repeater {
        model: ["Focus","Break","Long break"]
        IslandText { required property string modelData; height: 37; text: modelData; verticalAlignment: Text.AlignVCenter }
      }
    }
    DurationField { id: focusTime; y: 82; objectName: "focus-duration" }
    DurationField { id: restTime; y: 134; objectName: "break-duration" }
    DurationField { id: longTime; y: 186; objectName: "long-duration" }
    Text {
      x: 12; y: 238; width: parent.width-24; font.pixelSize: 12; color: card.invalid ? "#ff977c" : "#c5b7af"
      horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; textFormat: Text.PlainText
      text: card.invalid ? "Use 00:01 to 999:59" : card.store.started ?
        "Changing the current duration resets this interval." : "Long break after 4 rounds"
    }
    Row {
      anchors.horizontalCenter: parent.horizontalCenter; y: 292; spacing: 7
      Action { title: "Cancel"; onInvoked: card.customizing=false }
      Action { title: "Save"; selected: true; onInvoked: card.apply() }
    }
  }
}
