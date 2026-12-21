import QtQuick
import QtQuick.Controls as Controls
import qs.Commons
import "FocusLogic.js" as Logic

Item {
  id: page
  required property var island
  readonly property var store: island.bar.focusStore
  property bool archived: false
  property string message: ""
  property double now: Date.now()
  readonly property var active: store.tasks.filter(t=>!t.archived)
  readonly property int doneCount: active.filter(t=>t.done).length
  readonly property var rows: store.tasks.filter(t=>!!t.archived===archived).sort((a,b)=>
    Number(a.done)-Number(b.done) || (a.due || Infinity)-(b.due || Infinity))
  focus: true
  Timer { interval: 10000; running: true; repeat: true; onTriggered: page.now=Date.now() }
  function add() {
    now=Date.now()
    const editing=store.editId
    message=store.submit()
    if (message) return
    archived=false
    titleField.activate()
    const id=editing || store.tasks[store.tasks.length-1].id
    Qt.callLater(()=>{
      const index=page.rows.findIndex(t=>t.id===id)
      if (index>=0) list.positionViewAtIndex(index,ListView.Contain)
    })
  }
  Keys.onEscapePressed: {
    if (timerCard.customizing) timerCard.customizing=false
    else if (store.editId) { store.clearDraft(); message="" }
    else island.tab=0
  }
  Component.onCompleted: Qt.callLater(()=>page.forceActiveFocus())
  FocusTimer {
    id: timerCard
    objectName: "focus-timer"
    x: 0; y: 6; width: 217; height: 350
    enabled: page.store.ready; store: page.store
  }
  Rectangle {
    x: 226; y: 6; width: 554; height: 350; radius: 21; color: "#1b1b1d"
    Rectangle {
      x: 8; y: 7; width: parent.width-16; height: 51; color: "#242426"; radius: 15
      IslandText {
        x: 12; anchors.verticalCenter: parent.verticalCenter
        font.family: Style.font.family; font.pixelSize: 25; text: "󰄲"; color: "#ef9977"
      }
      IslandText {
        x: 48; y: 6; text: page.archived ? "Archive" : "To-do"
        font.bold: true; font.pixelSize: 16
      }
      IslandText {
        x: 48; y: 29; color: "#c7b7ad"; font.pixelSize: 11; font.letterSpacing: .6
        text: page.archived ? page.rows.length+" ARCHIVED" :
          (page.active.length-page.doneCount)+" OPEN   ·   "+page.doneCount+" DONE   ·   "+page.store.mode.toUpperCase()
      }
      Row {
        anchors.right: parent.right; anchors.rightMargin: 9; anchors.verticalCenter: parent.verticalCenter; spacing: 6
        Action { visible: page.store.removed.length>0; title: "Undo"; onInvoked: page.store.undo() }
        Action { title: page.archived ? "To-do" : "Archive"; selected: page.archived; onInvoked: page.archived=!page.archived }
        IslandButton {
          width: 34; height: 34; glyphSize: 19; surface: "#19191b"
          label: "Clear completed tasks"; glyph: "󰃢"
          enabled: page.doneCount>0; visible: !page.archived
          onInvoked: page.store.removeWhere(t=>t.done && !t.archived)
        }
      }
    }
    ListView {
      id: list; objectName: "tasks"
      x: 10; y: 67; width: parent.width-20; height: 205
      clip: true; spacing: 5; boundsBehavior: Flickable.StopAtBounds
      model: page.rows
      Controls.ScrollBar.vertical: Controls.ScrollBar { width: 7; policy: Controls.ScrollBar.AsNeeded }
      delegate: Rectangle {
        id: row
        required property var modelData
        readonly property var task: modelData
        readonly property bool chosen: page.store.selectedId===task.id
        readonly property string status: Logic.urgency(task,page.now)
        readonly property color tint: task.done ? "#8cbaa5" : status==="Overdue" ? "#ed796d" :
          status==="Due now" ? "#f09063" : status==="Due soon" ? "#f3c071" : task.due ? "#91b5dc" : "#887e7b"
        width: list.width-7; height: 37; radius: 10
        color: chosen ? "#392926" : hover.hovered ? "#333033" : "#262628"
        Rectangle { x: 0; y: 4; width: 3; height: parent.height-8; radius: 2; color: row.tint }
        IslandButton {
          x: 5; width: 35; height: parent.height; glyphSize: 20; flat: true
          glyph: row.task.done ? "󰄲" : "󰄱"; ink: row.task.done ? "#8cbaa5" : "#d9c9bf"
          label: row.task.done ? "Reopen" : "Mark done"
          onInvoked: page.store.change(row.task,"done")
        }
        Item {
          x: 42; height: parent.height; width: tools.x-x-6
          IslandText {
            anchors.left: parent.left; anchors.right: due.left; anchors.rightMargin: 7
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignLeft; text: row.task.title; font.pixelSize: 14
            font.strikeout: row.task.done; color: row.task.done ? "#998f88" : row.chosen ? "#ffc4a8" : "#f4e8df"
          }
          IslandText {
            id: due; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: 11; color: row.tint
            text: row.task.done ? "Done" : !row.task.due ? "" :
              (Qt.formatDateTime(new Date(row.task.due),"yyyyMMdd")===Qt.formatDateTime(new Date(page.now),"yyyyMMdd") ?
                Qt.formatDateTime(new Date(row.task.due),"HH:mm") : Qt.formatDateTime(new Date(row.task.due),"dd MMM HH:mm")) +
              (row.status ? "  ·  "+row.status : "")
          }
          HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: if (!page.archived && !row.task.done) page.store.select(row.task) }
        }
        Row {
          id: tools; anchors.right: parent.right; anchors.rightMargin: 3
          component Tool: IslandButton {
            width: 30; height: 37; flat: true; glyphSize: 16; ink: "#c9b7ae"
          }
          Tool {
            visible: !page.archived; glyph: "󰏫"; label: "Edit task"
            onInvoked: { page.store.edit(row.task); page.message=""; titleField.activate() }
          }
          Tool {
            glyph: page.archived ? "󰜌" : ""; label: page.archived ? "Restore" : "Archive"
            onInvoked: page.store.change(row.task,"archived")
          }
          Tool {
            visible: page.archived; glyph: "󰆴"; label: "Delete"
            onInvoked: { const key=row.task.id; page.store.removeWhere(t=>t.id===key) }
          }
        }
      }
    }
    Column {
      anchors.horizontalCenter: parent.horizontalCenter; y: 107; spacing: 8
      visible: !page.rows.length
      IslandText {
        anchors.horizontalCenter: parent.horizontalCenter
        font.family: Style.font.family; font.pixelSize: 35; text: "󰄬"; color: "#f29a78"
      }
      IslandText {
        anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 16; font.bold: true
        text: page.archived ? "No archived tasks" : "Your list is clear"
      }
      IslandText {
        anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 13; color: "#c1b3ad"
        text: page.archived ? "Move tasks here to save them for later." : "Add a to-do below or start a focus session."
      }
    }
    IslandText {
      x: 15; y: 278; width: 520; horizontalAlignment: Text.AlignLeft
      font.pixelSize: 12; color: page.message || page.store.error ? "#ff957f" : "#baaca6"
      text: page.store.error || page.message || (page.store.editId ? "Editing task  ·  Esc to cancel" :
        page.rows.length>5 ? "Scroll for more  ·  Click a task to focus" : "Click a task to focus  ·  Date and time optional")
    }
    Row {
      x: 10; y: 302; spacing: 6; enabled: page.store.ready
      FocusField {
        id: titleField; objectName: "task-title"; width: 281; hint: "Add a to-do"; limit: 240
        value: page.store.draft; onEdited: value=>{ page.store.draft=value; page.message="" }
        onAccepted: page.add()
      }
      FocusField {
        objectName: "task-date"; width: 111; hint: "DD-MM-YYYY"; limit: 10
        value: page.store.dayDraft; onEdited: value=>{ page.store.dayDraft=value; page.message="" }
        onAccepted: page.add()
      }
      FocusField {
        objectName: "task-time"; width: 78; hint: "HH:MM"; limit: 5
        value: page.store.timeDraft; onEdited: value=>{ page.store.timeDraft=value; page.message="" }
        onAccepted: page.add()
      }
      IslandButton {
        width: 46; height: 37; chosen: true; glyphSize: 21
        glyph: page.store.editId ? "󰄬" : "󰐕"; label: page.store.editId ? "Save task" : "Add task"
        onInvoked: page.add()
      }
    }
  }
  IslandLevels { x: 790; y: 6; width: 48; height: 350; island: page.island }
}
