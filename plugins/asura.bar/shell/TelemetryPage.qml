import QtQuick
import Quickshell.Io

Item {
  id: page
  required property var island
  readonly property var feed: island.bar.assistantFeed
  property var readings: ({})
  readonly property var gateway: readings.gateway || ({})
  readonly property bool billed: gateway.dailyUSD != null
  readonly property var window: (readings.rows || []).filter(r => r.used != null).sort((a,b)=>b.tokens-a.tokens)[0]
  readonly property color muted: "#afa7a3"
  readonly property color peach: "#f29c78"
  readonly property color green: "#8dcf9f"
  readonly property color blue: "#83c3d6"
  function count(n) {
    if (n == null) return "—"
    return n >= 1e6 ? (n/1e6).toFixed(2)+"M" : n >= 1000 ? (n/1000).toFixed(1)+"k" : String(n)
  }
  Component.onCompleted: { feed.showing=true; feed.seen=feed.newest }
  Component.onDestruction: if (feed) feed.showing=false
  Connections { target: page.feed; function onNewestChanged() { page.feed.seen=page.feed.newest } }
  Process {
    id: update
    command: ["/usr/bin/python3","-IB",decodeURIComponent(Qt.resolvedUrl("telemetry.py").toString().slice(7))]
    running: true
    stdout: StdioCollector { onStreamFinished: { try { page.readings=JSON.parse(text) } catch(e) { page.readings={} } } }
  }
  Timer { interval: 15000; running: true; repeat: true; onTriggered: if (!update.running) update.running=true }
  component Box: Rectangle {
    radius: 12; color: "#201f24"; border.width: 1; border.color: "#3a383f"
  }
  component Small: IslandText {
    color: page.muted; font.pixelSize: 12
    horizontalAlignment: Text.AlignLeft
  }
  component Meter: Rectangle {
    property real value: 0
    property color tint: page.peach
    height: 9; radius: 5; color: "#35333a"
    Rectangle {
      height: parent.height; radius: 5; color: parent.tint
      width: Math.max(0, Math.min(1, parent.value))*parent.width
      Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
    }
  }
  Box {
    x: 0; y: 6; width: 218; height: 350; radius: 23; color: "#181719"
    border.color: page.peach; border.width: 2
    Box {
      x: 15; y: 15; width: 188; height: 51
      Rectangle { x: 12; y: 14; width: 10; height: 10; radius: 5; color: page.readings.age != null ? page.green : page.muted }
      IslandText { x: 31; y: 7; font.bold: true; font.pixelSize: 16; text: page.readings.age != null ? "Usage linked" : "No recent data" }
      Small { x: 31; y: 28; text: page.gateway.cachePercent != null ? "Cache  "+page.gateway.cachePercent+"%" : "Omarchy  ·  Local" }
    }
    Rectangle { y: 79; height: 1; width: 214; x: 2; color: "#383439" }
    Small { x: 16; y: 94; font.bold: true; text: page.billed ? "DAILY SPEND" : "TOKENS TODAY" }
    IslandText {
      x: 15; y: 113; width: 188; horizontalAlignment: Text.AlignLeft; font.pixelSize: 29; font.bold: true
      text: page.billed ? "$"+page.gateway.dailyUSD.toFixed(2) : page.count(page.readings.total)
    }
    Meter {
      x: 16; y: 156; width: 186; height: 12; radius: 7
      value: page.billed ? (page.gateway.capUSD ? page.gateway.dailyUSD/page.gateway.capUSD : 0) : (page.window?.used || 0)
    }
    Small {
      x: 16; y: 175; width: 186
      text: page.billed ? (page.gateway.capUSD ? "$"+page.gateway.capUSD+" cap  ·  Daily" : "No daily cap reported") :
        page.window ? page.window.sub+"  ·  "+Math.round(100*page.window.used)+"%  ·  Reset "+page.window.reset : "No limit reported"
    }
    Small { x: 16; y: 208; font.bold: true; text: "LIVE PERFORMANCE" }
    Repeater {
      model: ["Local Ollama", "Cloud API"]
      Box {
        required property int index
        required property string modelData
        x: 15; y: 232+index*52; width: 188; height: 46
        IslandText { x: 10; y: 10; width: 24; font.pixelSize: 20; color: index ? page.blue : page.muted; text: index ? "󰅟" : "󰍛" }
        IslandText { x: 43; y: 5; text: modelData; font.bold: true }
        Small { x: 43; y: 24; text: index ? page.gateway.cloudMs != null ? page.gateway.cloudMs+" ms" : "Latency unavailable" :
            page.gateway.localTPS != null ? page.gateway.localTPS+" tokens/s" : "No speed reported" }
      }
    }
  }
  Box {
    x: 227; y: 6; width: 553; height: 350; radius: 23; color: "#171619"; border.width: 2
    IslandText { x: 16; y: 15; font.family: "monospace"; font.bold: true; font.pixelSize: 16; text: "AI Token & API Telemetry" }
    Small { x: 16; y: 39; text: page.billed ? "Omarchy  /  Local gateway" : "Omarchy Agents  /  Usage summaries" }
    Box {
      x: 405; y: 21; width: 130; height: 28; radius: 14
      IslandText { anchors.centerIn: parent; font.pixelSize: 12; text: page.readings.age != null ? "Updated "+Math.floor(page.readings.age/60)+"m ago" : "Waiting for data" }
    }
    Rectangle { y: 66; x: 2; height: 1; width: 549; color: "#383439" }
    Small { x: 15; y: 78; text: "PROVIDER USAGE"; font.bold: true }
    Small { x: 238; y: 78; width: 299; horizontalAlignment: Text.AlignRight; text: "Daily tokens   /   Provider limit used" }
    Repeater {
      model: page.readings.rows || []
      Box {
        required property int index
        required property var modelData
        readonly property color accent: [page.peach,page.blue,page.green][index]
        x: 14; y: 101+index*52; width: 525; height: 46
        Rectangle {
          x: 7; y: 6; width: 34; height: 34; radius: 10; color: "#302e34"
          IslandText { anchors.centerIn: parent; font.pixelSize: 21; color: parent.parent.accent; text: ["✺","✦","◎"][index] }
        }
        IslandText { x: 50; y: 5; font.bold: true; text: modelData.name }
        Small { x: 50; y: 24; text: modelData.sub }
        Small {
          x: 154; y: 5; width: 355; horizontalAlignment: Text.AlignRight
          text: page.count(modelData.tokens)+" today    /    "+(modelData.used != null ?
            modelData.label+"   "+Math.round(100*modelData.used)+"%"+(modelData.stale ? "  ·  cached" : "") :
            modelData.ready ? "No limit reported" : "Not linked")
        }
        Meter { x: 154; y: 27; width: 355; tint: parent.accent; value: modelData.used || 0 }
      }
    }
    Small { x: 16; y: 263; text: "CONFIGURED MCP SERVERS"; font.bold: true }
    Row {
      x: 15; y: 284; spacing: 6
      Repeater {
        model: page.readings.mcp?.length ? page.readings.mcp.slice(0,4) : ["None configured"]
        Box {
          required property string modelData
          width: Math.min(124, tag.implicitWidth+22); height: 26
          IslandText { id: tag; anchors.centerIn: parent; width: parent.width-14; font.pixelSize: 12; text: modelData }
        }
      }
    }
    Small {
      x: 16; y: 320; width: 521
      text: (page.readings.prompts || 0)+" prompts today     •     "+(page.billed?"Gateway linked":"Billing unavailable")+"     •     Errors  "+(page.gateway.errors ?? "—")
    }
  }
  IslandLevels { x: 790; y: 6; width: 48; height: 350; island: page.island }
}
