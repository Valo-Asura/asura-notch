import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons

Item {
  id: sys
  required property var island
  property var info: ({})
  property int cpu: -1
  property int gpu: -1
  property var samples: []
  function percent(part, total) { return total > 0 ? Math.min(100, Math.max(0, Math.round(100*part/total))) : -1 }
  function size(n) { return (n/1073741824).toFixed(1) + " GiB" }
  function sample(s) {
    const prev = info
    if (prev.total && s.total > prev.total) {
      cpu = 100 - percent(s.idle-prev.idle, s.total-prev.total)
      if (s.clock && prev.clock) gpu = percent(s.busy-prev.busy, s.clock-prev.clock)
      samples = samples.slice(-59).concat([{c:cpu,g:gpu}])
      plot.requestPaint()
    }
    info = s
  }
  Process {
    id: readStats
    command: ["/usr/bin/python3","-IB",decodeURIComponent(Qt.resolvedUrl("stats.py").toString().slice(7))]
    running: true
    stdout: StdioCollector { onStreamFinished: { try { sys.sample(JSON.parse(text)) } catch (err) {} } }
  }
  Timer {
    interval: sys.samples.length < 4 ? 420 : 1200
    running: sys.visible; repeat: true
    onTriggered: if (!readStats.running) readStats.running = true
  }

  component Meter: Item {
    id: meter
    required property string glyph
    required property string title
    required property string detail
    required property int amount
    required property color tone
    width: 294; height: 50
    IslandText { x: 0; y: 0; width: 25; font.family: Style.font.family; font.pixelSize: 21; text: meter.glyph; color: meter.tone }
    Rectangle {
      x: 32; y: 4; height: 14; width: 260; radius: 8; color: "#312d2a"
      border.width: 1; border.color: Qt.alpha(meter.tone,.63)
      Rectangle {
        x: 3; y: 3; width: (parent.width-6)*Math.max(0,meter.amount)/100; height: 8; radius: 5; color: meter.tone
        Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
      }
    }
    IslandText { x: 3; y: 24; width: 218; text: meter.title; horizontalAlignment: Text.AlignLeft; font.pixelSize: 12 }
    IslandText { x: 204; y: 24; width: 87; text: meter.detail; horizontalAlignment: Text.AlignRight; font.pixelSize: 12; color: meter.tone }
  }
  Rectangle {
    x: 0; y: 6; width: 330; height: 350; radius: 24; color: "#201e1f"
    Rectangle {
      x: 18; y: 14; width: 77; height: 77; radius: 39; color: "#312323"; border.color: "#de896c"; border.width: 2
      Image { anchors.centerIn: parent; width: 54; height: 54; source: "crown.svg"; sourceSize: Qt.size(120,120) }
    }
    Column {
      x: 111; y: 21; spacing: 5
      IslandText { font.pixelSize: 19; font.bold: true; text: sys.info.user || "System"; color: "#f2a083" }
      IslandText { text: sys.info.os || "Linux"; font.pixelSize: 13 }
      IslandText { text: sys.info.model || ""; width: 208; horizontalAlignment: Text.AlignLeft; font.pixelSize: 12; color: "#bfb3ab" }
    }
    Rectangle { x: 17; y: 109; width: 296; height: 1; color: "#49413c" }
    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter; y: 99; width: 75; height: 22; color: parent.color
      IslandText { anchors.centerIn: parent; text: "System"; color: "#e59a7f"; font.bold: true }
    }
    Column {
      x: 17; y: 128; spacing: 4
      Meter {
        glyph: "󰍛"; title: "CPU  ·  " + (sys.info.cores || "–") + " cores"; tone: "#ef8063"; amount: sys.cpu
        detail: (amount < 0 ? "…" : amount+"%") + (sys.info.temp ? "   "+sys.info.temp+"°C" : "")
      }
      Meter {
        glyph: "󰘚"; tone: "#8bc8ae"; amount: sys.percent(sys.info.used,sys.info.ram)
        title: sys.info.ram ? "RAM  ·  "+sys.size(sys.info.used*1024)+" / "+sys.size(sys.info.ram*1024) : "Memory"
        detail: amount < 0 ? "–" : amount+"%"
      }
      Meter {
        glyph: "󰢮"; tone: "#d3bc68"; amount: sys.gpu
        title: sys.info.mhz ? "GPU  ·  "+sys.info.mhz+" MHz" : "GPU"; detail: amount < 0 ? "–" : amount+"%"
      }
      Meter {
        glyph: "󰋊"; tone: "#e5a562"; amount: sys.percent(sys.info.diskUsed,sys.info.disk)
        title: sys.info.disk ? "/  ·  "+sys.size(sys.info.diskUsed)+" / "+sys.size(sys.info.disk) : "Storage"
        detail: amount < 0 ? "–" : amount+"%"
      }
    }
  }
  Rectangle {
    x: 339; y: 6; width: 499; height: 350; radius: 24; color: "#202022"
    IslandText { x: 21; y: 21; text: "Activity"; font.pixelSize: 21; font.bold: true }
    Action { anchors.right: parent.right; anchors.rightMargin: 16; y: 15; glyph: "󰆍"; title: "Open btop"; selected: true; onInvoked: sys.island.launch("omarchy-launch-or-focus-tui btop") }
    Rectangle {
      x: 16; y: 65; width: 467; height: 215; radius: 14; color: "#161618"
      Canvas {
        id: plot
        anchors.fill: parent; anchors.margins: 13
        onPaint: {
          const c = getContext("2d")
          c.reset()
          for (let i=0;i<5;i++) {
            c.strokeStyle = "#302d2c"; c.lineWidth = 1
            c.beginPath(); c.moveTo(0,i*(height-2)/4+1); c.lineTo(width,i*(height-2)/4+1); c.stroke()
          }
          const list=sys.samples
          function series(k,col) {
            c.lineWidth=2.5; c.lineCap="round"; c.lineJoin="round"; c.strokeStyle=col; c.beginPath()
            let started=false
            for (let j=0;j<list.length;j++) {
              if (list[j][k]<0) continue
              const x=2+(width-4)*j/Math.max(1,list.length-1), y=3+(height-6)*(1-list[j][k]/100)
              if (!started) c.moveTo(x,y)
              c.lineTo(x+.2,y); started=true
            }
            c.stroke()
          }
          series("g","#d3bc68"); series("c","#ef8063")
        }
      }
      IslandText { anchors.centerIn: parent; visible: sys.samples.length < 2; text: "Reading activity…"; color: "#ada39b" }
    }
    Row {
      x: 22; y: 305; spacing: 20
      IslandText { text: "●   CPU"; font.bold: true; color: "#ef8063" }
      IslandText { text: "●   GPU"; font.bold: true; color: "#d3bc68" }
    }
    IslandText { anchors.right: parent.right; anchors.rightMargin: 20; y: 305; text: sys.island.bar.uptimeLabel; color: "#c9bdb4" }
  }
}
