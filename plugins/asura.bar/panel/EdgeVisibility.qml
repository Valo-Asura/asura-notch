import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Commons
import qs.Ui

// Adapted from arielhernandezmusa's MIT-licensed Dock-style Bar Auto-hide.
Item {
  id: root
  required property var win
  required property var bar
  readonly property var surface: win ? win.contentItem : null
  readonly property string edge: bar ? bar.position : "top"
  readonly property bool barOff: !!bar && bar.barHidden

  readonly property var monitor: win && win.screen ? Hyprland.monitorFor(win.screen) : null
  readonly property bool occupied: {
    var workspace = monitor ? monitor.activeWorkspace : null
    if (!workspace) return false
    var ipc = monitor.lastIpcObject
    var special = ipc && ipc.specialWorkspace ? ipc.specialWorkspace.name : ""
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      var on = toplevels[i].workspace
      if (on && (on.id === workspace.id || (special && on.name === special))) return true
    }
    return false
  }

  readonly property bool autohide: bar.skullAuto && occupied
  readonly property bool held: hover.hovered || press.active || (!!bar && (!!bar.activePopout || bar.controlCenterOpen || bar.assistantFeed.flash || bar.focusStore.pulse))
  property bool revealed: false
  readonly property bool tucked: autohide && !revealed && !bar.assistantFeed.flash && !bar.focusStore.pulse && !bar.controlCenterOpen && !bar.activePopout

  onHeldChanged: {
    if (held) {
      hideTimer.stop()
      if (!revealed) revealTimer.restart()
    } else {
      revealTimer.stop()
      hideTimer.restart()
    }
  }

  Timer {
    id: revealTimer
    interval: 120
    onTriggered: root.revealed = true
  }
  Timer {
    id: hideTimer
    interval: 350
    onTriggered: root.revealed = false
  }

  // On the bar's root item, above every widget, so none of them can take the
  // hover away from it.
  HoverHandler { id: hover; parent: root.surface }
  // Keeps the bar out while a widget is dragged off it.
  PointHandler { id: press; parent: root.surface }

  // 0 is fully out, 1 fully tucked.
  property real tuck: tucked ? 1 : 0
  Behavior on tuck {
    NumberAnimation { duration: Style.duration(root.tucked ? 120 : 180); easing.type: Easing.OutCubic }
  }

  // One pixel stays on screen to catch the pointer.
  readonly property int thickness: win ? (bar && bar.vertical ? win.width : win.height) : 0
  readonly property int offset: -Math.round(tuck * Math.max(0, thickness - 1))

  // A dock on the bar's edge would cover the bar, and the pixel that brings it
  // back. There the bar keeps its reserved room, which shrinks to that pixel as
  // it tucks, so the dock stands clear of it and windows make way for it.
  property var dockConfig: ({})
  readonly property bool sharesEdge: dockConfig.visibility !== "off" && (dockConfig.position || "bottom") === edge

  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try {
        root.dockConfig = JSON.parse(text()).dock || {}
      } catch (e) {
        // Caught mid-save; the next change reads it whole.
      }
    }
  }

  // The panel owns its geometry. Turning off auto-hide bypasses any
  // remaining tuck animation and immediately reserves the whole strip.
  readonly property bool engaged: !!win && !!bar && bar.skullAuto && !barOff && thickness > 0
}
