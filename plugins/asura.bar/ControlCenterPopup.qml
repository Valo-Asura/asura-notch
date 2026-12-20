import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root

  required property Item anchorItem
  required property QtObject bar
  property bool open: false
  required property bool appBarEnabled
  signal toggleAppBar()
  signal closeRequested()

  visible: false
  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function close() {
    root.closeRequested()
  }

  // First-party service proxies (granted to kind: "bar" plugins by shell.qml)
  readonly property var idleService: bar && bar.shell ? bar.shell.firstPartyServiceFor("omarchy.idle") : null
  readonly property var notificationService: bar && bar.shell ? bar.shell.firstPartyServiceFor("omarchy.notifications") : null
  readonly property var nightlightService: bar && bar.shell ? bar.shell.firstPartyServiceFor("omarchy.nightlight") : null
  readonly property var mediaService: bar && bar.shell ? bar.shell.firstPartyServiceFor("omarchy.media") : null

  readonly property bool caffeineActive: idleService ? !!idleService.stayAwake : false
  readonly property bool dndActive: notificationService ? !!notificationService.doNotDisturb : false
  readonly property bool nightlightActive: nightlightService ? !!nightlightService.enabled : false
  readonly property bool musicPlaying: !!(mediaService && mediaService.activePlayer && mediaService.activePlayer.isPlaying)

  // Live theme name
  property string themeName: "—"
  FileView {
    id: themeNameFile
    path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy/current/theme.name"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      var raw = String(text() || "").trim()
      if (!raw) return
      root.themeName = raw.replace(/-/g, " ").replace(/\b\w/g, function(ch) { return ch.toUpperCase() })
    }
  }

  // Live Local AI status (from omarchy-models state file)
  property bool localAiActive: false
  FileView {
    id: localAiFile
    path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy/agent-local/status.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try {
        var data = JSON.parse(text() || "{}")
        var models = data.models || {}
        var anyActive = false
        for (var k in models) {
          if (models[k] && models[k].unit === "active") { anyActive = true; break }
        }
        root.localAiActive = anyActive
      } catch (e) {
        root.localAiActive = false
      }
    }
  }

  // Live RAM & CPU metrics (polled ONLY while popup is open)
  property int ramPercent: 0
  property int cpuPercent: -1
  property real prevCpuIdle: -1
  property real prevCpuTotal: -1

  // Live Tailscale & Screen Recording status (refreshed when popup opens)
  property bool tailscaleAvailable: false
  property bool tailscaleActive: false
  property bool recordingActive: false

  function refreshStats() {
    if (!statsProc.running) statsProc.running = true
  }

  function refreshStatuses() {
    if (!tailscaleProbe.running) tailscaleProbe.running = true
    if (!recProbe.running) recProbe.running = true
  }

  onOpenChanged: {
    if (open) {
      prevCpuTotal = -1
      cpuPercent = -1
      localAiFile.reload()
      themeNameFile.reload()
      refreshStats()
      refreshStatuses()
    }
  }

  Timer {
    interval: root.cpuPercent < 0 ? 350 : 2000
    running: root.open
    repeat: true
    onTriggered: root.refreshStats()
  }

  Process {
    id: statsProc
    command: ["sh", "-c", "awk '/MemTotal/{t=$2} /MemAvailable/{a=$2} END{printf \"RAM %d\\n\", (t>0?((t-a)*100/t):0)}' /proc/meminfo; head -n1 /proc/stat"]
    stdout: StdioCollector {
      onStreamFinished: {
        var lines = String(text || "").trim().split("\n")
        for (var i = 0; i < lines.length; i++) {
          var parts = lines[i].trim().split(/\s+/)
          if (parts[0] === "RAM" && parts.length >= 2) {
            root.ramPercent = Math.max(0, Math.min(100, parseInt(parts[1], 10) || 0))
          } else if (parts[0] === "cpu" && parts.length >= 5) {
            var user = Number(parts[1]) || 0
            var nice = Number(parts[2]) || 0
            var sys = Number(parts[3]) || 0
            var idle = Number(parts[4]) || 0
            var iowait = Number(parts[5]) || 0
            var irq = Number(parts[6]) || 0
            var softirq = Number(parts[7]) || 0
            var steal = Number(parts[8]) || 0
            var idleAll = idle + iowait
            var total = user + nice + sys + idleAll + irq + softirq + steal
            if (root.prevCpuTotal >= 0 && total > root.prevCpuTotal) {
              var dt = total - root.prevCpuTotal
              var di = idleAll - root.prevCpuIdle
              root.cpuPercent = Math.max(0, Math.min(100, Math.round((dt - di) * 100 / dt)))
            }
            root.prevCpuTotal = total
            root.prevCpuIdle = idleAll
          }
        }
      }
    }
  }

  Process {
    id: tailscaleProbe
    command: ["sh", "-c", "command -v tailscale >/dev/null || exit 2; timeout 3 tailscale status --peers=false --json 2>/dev/null | jq -e '.BackendState == \"Running\"' >/dev/null"]
    onExited: function(code) {
      root.tailscaleAvailable = (code !== 2)
      root.tailscaleActive = (code === 0)
    }
  }

  Process {
    id: tailscaleChange
    command: ["timeout", "10", "tailscale", root.tailscaleActive ? "down" : "up"]
    onExited: function(code) {
      tailscaleProbe.running = true
      if (code !== 0) Quickshell.execDetached(["omarchy-notification-send", "Tailscale", strings.t("tailscaleError")])
    }
  }

  Process {
    id: recProbe
    command: ["omarchy-capture-screenrecording", "--status"]
    onExited: function(code) {
      root.recordingActive = (code === 0)
    }
  }

  readonly property color tileBg: Util.alpha(Commons.Color.popups.text, 0.065)
  readonly property color tileHoverBg: Util.alpha(Commons.Color.accent, 0.17)
  readonly property color tileBorder: Util.alpha(Commons.Color.popups.text, 0.14)
  readonly property color tileHoverBorder: Util.alpha(Commons.Color.accent, 0.66)
  readonly property color secondary: Util.mix(Commons.Color.popups.text, Commons.Color.popups.background, 0.26)
  readonly property string uiFont: "Adwaita Sans"

  // Reusable small toggle pill switch
  component PillSwitch: Item {
    id: pillSwitch
    property bool checked: false
    implicitWidth: Style.space(26)
    implicitHeight: Style.space(14)

    Rectangle {
      anchors.fill: parent
      radius: height / 2
      color: pillSwitch.checked ? Commons.Color.accent : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.22)
      Behavior on color { ColorAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }

      Rectangle {
        width: parent.height - Style.space(4)
        height: width
        radius: width / 2
        y: Style.space(2)
        x: pillSwitch.checked ? parent.width - width - Style.space(2) : Style.space(2)
        color: Commons.Color.foreground
        Behavior on x { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
      }
    }
  }

  // Reusable circular metric gauge
  component RingGauge: Canvas {
    property int value: 0
    property color ringColor: Commons.Color.accent
    property color trackColor: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.15)

    implicitWidth: Style.space(18)
    implicitHeight: Style.space(18)
    Component.onCompleted: requestPaint()
    onValueChanged: requestPaint()
    onRingColorChanged: requestPaint()
    onTrackColorChanged: requestPaint()
    onWidthChanged: requestPaint()

    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var cx = width / 2
      var cy = height / 2
      var r = Math.min(cx, cy) - Style.spaceReal(1.6)
      var lw = Style.spaceReal(2.2)

      ctx.lineWidth = lw
      ctx.lineCap = "round"

      ctx.beginPath()
      ctx.strokeStyle = trackColor
      ctx.arc(cx, cy, r, 0, Math.PI * 2)
      ctx.stroke()

      if (value > 0) {
        var start = -Math.PI / 2
        var end = start + (Math.PI * 2) * (Math.max(0, Math.min(100, value)) / 100)
        ctx.beginPath()
        ctx.strokeStyle = ringColor
        ctx.arc(cx, cy, r, start, end)
        ctx.stroke()
      }
    }
  }

  component MetricCard: Rectangle {
    id: metric
    required property string icon
    required property string label
    required property int percent
    required property color tint

    implicitHeight: Style.space(51)
    radius: Style.space(8)
    color: root.tileBg
    border.width: 1
    border.color: root.tileBorder

    ColumnLayout {
      anchors.centerIn: parent
      spacing: Style.space(3)
      RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: Style.space(5)
        Text {
          textFormat: Text.PlainText
          text: metric.icon
          color: root.secondary
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          textFormat: Text.PlainText
          text: metric.label
          color: Commons.Color.popups.text
          font.family: root.uiFont
          font.pixelSize: Style.font.caption
          font.weight: Font.DemiBold
        }
      }
      RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: Style.space(5)
        RingGauge {
          value: metric.percent
          ringColor: metric.tint
        }
        Text {
          textFormat: Text.PlainText
          text: metric.percent < 0 ? "—" : Commons.I18n.formatNumber(metric.percent) + "%"
          color: Commons.Color.popups.text
          font.family: root.uiFont
          font.pixelSize: Style.font.caption
        }
      }
    }
  }

  // Reusable 3x3 action/toggle tile
  component ControlTile: Rectangle {
    id: tile
    property string icon: ""
    property string label: ""
    property string hint: ""
    property bool hasSwitch: true
    property bool active: false
    signal clicked()

    implicitWidth: Style.space(130)
    implicitHeight: Math.round((2 * Style.space(51) - Style.space(6)) / 3)
    radius: Style.space(8)
    color: tileMouse.containsMouse ? root.tileHoverBg : root.tileBg
    border.width: 1
    border.color: tileMouse.containsMouse || (tile.active && !tile.hasSwitch) ? root.tileHoverBorder : root.tileBorder

    Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
    Behavior on border.color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: Style.space(7)
      anchors.rightMargin: Style.space(7)
      spacing: Style.space(5)

      Text {
        textFormat: Text.PlainText
        text: tile.icon
        color: tile.active ? Commons.Color.accent : Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.icon
      }

      Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        text: tileMouse.containsMouse && tile.hint ? tile.hint : tile.label
        color: Commons.Color.popups.text
        font.family: root.uiFont
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
      }

      PillSwitch {
        visible: tile.hasSwitch
        checked: tile.active
      }
    }

    MouseArea {
      id: tileMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: tile.hint ? Qt.ArrowCursor : Qt.PointingHandCursor
      onClicked: if (!tile.hint) tile.clicked()
    }
  }

  PopupCard {
    id: popup
    anchorItem: root.anchorItem
    bar: root.bar
    owner: root
    open: root.open
    centerOnBar: true
    margin: Style.space(2)
    padding: Style.space(10)
    borderSpec: Border.flat(Util.alpha(Util.mix(Commons.Color.accent, Commons.Color.foreground, 0.35), 0.85), Style.space(1.5))
    contentWidth: fittedContentWidth(mainRow.implicitWidth + verticalContentInset)
    readonly property real contentScale: Math.min(1, (contentWidth - verticalContentInset) / Math.max(1, mainRow.implicitWidth))
    contentHeight: fittedContentHeight(Math.ceil(mainRow.implicitHeight * contentScale))

    RowLayout {
      id: mainRow
      anchors.centerIn: parent
      scale: popup.contentScale
      spacing: Style.space(12)

      // Left column: Theme card + RAM/CPU cards
      ColumnLayout {
        spacing: Style.space(6)

        // Theme card
        Rectangle {
          id: themeCard
          implicitWidth: Style.space(150)
          implicitHeight: Style.space(51)
          radius: Style.space(8)
          color: themeMouse.containsMouse ? root.tileHoverBg : root.tileBg
          border.width: 1
          border.color: themeMouse.containsMouse ? root.tileHoverBorder : root.tileBorder

          Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

          RowLayout {
            anchors.fill: parent
            anchors.margins: Style.space(8)
            spacing: Style.space(12)

            Rectangle {
              implicitWidth: Style.space(30)
              implicitHeight: Style.space(30)
              radius: Style.space(8)
              gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Commons.Color.warning }
                GradientStop { position: 0.5; color: Commons.Color.urgent }
                GradientStop { position: 1.0; color: Commons.Color.accent }
              }

              Text {
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: "󰏘"
                color: Commons.Color.background
                font.family: Style.font.family
                font.pixelSize: Style.font.heading
              }
            }

            ColumnLayout {
              Layout.fillWidth: true
              spacing: Style.space(2)

              Text {
                textFormat: Text.PlainText
                text: strings.t("theme")
                color: Commons.Color.popups.text
                font.family: root.uiFont
                font.pixelSize: Style.font.body
                font.bold: true
              }

              Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: root.themeName
                color: root.secondary
                font.family: root.uiFont
                font.pixelSize: Style.font.bodySmall
                elide: Text.ElideRight
              }
            }
          }

          MouseArea {
            id: themeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              root.close()
              if (root.bar) root.bar.run("omarchy-shell shell summon omarchy.image-picker '{\"source\":\"themes\"}'")
            }
          }
        }

        RowLayout {
          spacing: Style.space(6)

          MetricCard {
            implicitWidth: (themeCard.implicitWidth - parent.spacing) / 2
            icon: "󰘚"
            label: strings.t("ram")
            percent: root.ramPercent
            tint: Commons.Color.urgent
          }
          MetricCard {
            implicitWidth: (themeCard.implicitWidth - parent.spacing) / 2
            icon: "󰍛"
            label: strings.t("cpu")
            percent: root.cpuPercent
            tint: Commons.Color.accent
          }
        }
      }

      // Right 3x3 control grid
      GridLayout {
        Layout.alignment: Qt.AlignVCenter
        columns: 3
        rowSpacing: Style.space(6)
        columnSpacing: Style.space(6)

        ControlTile {
          icon: "󱂬"
          label: strings.t("appBar")
          hasSwitch: true
          active: root.appBarEnabled
          onClicked: root.toggleAppBar()
        }

        ControlTile {
          icon: "󰝚"
          label: strings.t("music")
          hasSwitch: true
          active: root.musicPlaying
          onClicked: {
            if (root.mediaService && root.mediaService.activePlayer) {
              root.mediaService.runAction("playPause", false, "")
            } else if (root.bar) {
              root.close()
              root.bar.run("omarchy-launch-or-focus-tui cliamp")
            }
          }
        }

        ControlTile {
          icon: "󱗼"
          label: strings.t("tailscale")
          hasSwitch: root.tailscaleAvailable
          onClicked: tailscaleChange.running = true
          active: root.tailscaleActive
          hint: root.tailscaleAvailable ? "" : strings.t("unavailable")
          enabled: !tailscaleChange.running && !tailscaleProbe.running
          opacity: enabled && root.tailscaleAvailable ? 1 : 0.60
        }
        ControlTile {
          icon: "󰙴"
          label: strings.t("local")
          hasSwitch: false
          active: root.localAiActive
          onClicked: {
            root.close()
            if (root.bar) root.bar.run("omarchy-shell shell summon omarchy.agents '{}'")
          }
        }

        ControlTile {
          icon: "󰀠"
          label: strings.t("reminder")
          hasSwitch: false
          onClicked: {
            root.close()
            if (root.bar) root.bar.run("omarchy-reminder -i")
          }
        }

        ControlTile {
          icon: "󰅶"
          label: strings.t("caffeine")
          hasSwitch: false
          active: root.caffeineActive
          onClicked: {
            if (root.idleService) root.idleService.setIdleEnabled(root.caffeineActive)
          }
        }

        ControlTile {
          icon: "󰂛"
          label: strings.t("silent")
          hasSwitch: false
          active: root.dndActive
          onClicked: {
            if (root.notificationService) root.notificationService.setDoNotDisturb(!root.dndActive)
          }
        }

        ControlTile {
          icon: "󰖔"
          label: strings.t("night")
          hasSwitch: true
          active: root.nightlightActive
          onClicked: {
            if (root.nightlightService) root.nightlightService.setNightlight(!root.nightlightActive)
          }
        }

        ControlTile {
          icon: "󰕧"
          label: strings.t(root.recordingActive ? "stop" : "record")
          hasSwitch: false
          active: root.recordingActive
          onClicked: {
            root.close()
            if (root.bar) {
              root.bar.run(root.recordingActive
                ? "omarchy-capture-screenrecording --stop-recording"
                : "omarchy-menu toggle trigger.capture.screenrecord")
            }
          }
        }
      }
    }
  }
}
