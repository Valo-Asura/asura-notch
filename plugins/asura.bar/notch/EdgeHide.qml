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
  readonly property bool held: hover.hovered || press.active || (!!bar && (!!bar.activePopout || bar.controlCenterOpen || bar.assistantFeed.flash))
  property bool revealed: false
  readonly property bool tucked: autohide && !revealed && !bar.assistantFeed.flash && !bar.controlCenterOpen && !bar.activePopout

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

  // The bar's panel binds its own margins and exclusive zone, so these only
  // override them for a while and put those bindings back when let go: while
  // the bar is toggled off, which is the panel's to handle, and for good when
  // the widget is removed.
  readonly property bool engaged: !!win && !!bar && bar.skullAuto && !barOff && thickness > 0

  // The compositor reserves the zone plus the margin, so a zone that cancels the
  // margin out reserves nothing. Not done with exclusionMode, which Quickshell
  // sets back to Normal whenever the panel's zone changes.
  Binding {
    id: zoneOverride
    target: root.win
    property: "exclusiveZone"
    value: -root.offset
    when: root.engaged && !root.sharesEdge
    restoreMode: Binding.RestoreBindingOrValue
  }
  Binding {
    id: topOverride
    target: root.win
    property: "margins.top"
    value: root.offset
    when: root.engaged && root.edge === "top"
    restoreMode: Binding.RestoreBindingOrValue
  }
  Binding {
    id: bottomOverride
    target: root.win
    property: "margins.bottom"
    value: root.offset
    when: root.engaged && root.edge === "bottom"
    restoreMode: Binding.RestoreBindingOrValue
  }
  Binding {
    id: leftOverride
    target: root.win
    property: "margins.left"
    value: root.offset
    when: root.engaged && root.edge === "left"
    restoreMode: Binding.RestoreBindingOrValue
  }
  Binding {
    id: rightOverride
    target: root.win
    property: "margins.right"
    value: root.offset
    when: root.engaged && root.edge === "right"
    restoreMode: Binding.RestoreBindingOrValue
  }

  // Let go by hand, as a Binding does not restore when it is destroyed.
  Component.onDestruction: {
    zoneOverride.when = false
    topOverride.when = false
    bottomOverride.when = false
    leftOverride.when = false
    rightOverride.when = false
  }

}
