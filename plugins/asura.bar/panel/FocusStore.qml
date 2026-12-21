import QtQuick
import Quickshell.Io
import qs.Commons
import "FocusLogic.js" as Logic

// Lives on the bar, independent of popup, monitor and tab lifetimes.
Item {
  id: store
  required property var bar
  readonly property string directory: bar.stateHome + "/omarchy/asura-focus"
  property bool ready: false
  property string error: ""
  property var tasks: []
  property string selectedId: ""
  property var lengths: [1500,300,900]
  property int phase: 0
  property int rounds: 0
  property double deadline: 0
  property int remaining: 1500
  property bool started: false
  readonly property bool running: deadline > 0
  readonly property string mode: ["Focus","Break","Long break"][phase]
  readonly property string caption: (running ? mode : "Paused") + " " + Logic.clock(remaining)
  readonly property string selectedTitle: tasks.find(t => t.id===selectedId)?.title || ""
  property string draft: ""
  property string dayDraft: ""
  property string timeDraft: ""
  property string editId: ""
  property var removed: []
  property string notice: ""
  readonly property bool pulse: flash.running && !bar.dndActive && !bar.sessionLocked

  Process {
    id: setup
    command: ["/usr/bin/mkdir","-p","-m","700",store.directory]
    running: true
    onExited: code => {
      if (code === 0) file.path = store.directory + "/state.json"
      else store.error = "Could not open the task folder"
    }
  }
  FileView {
    id: file
    printErrors: false
    atomicWrites: true
    onLoaded: {
      if (store.ready) return
      try {
        const data=JSON.parse(text())
        if (data.version!==1 || !Array.isArray(data.tasks) || !data.tasks.every(t =>
            t && typeof t.id==="string" && typeof t.title==="string" && Number.isFinite(t.due)) ||
            !Array.isArray(data.lengths) || data.lengths.length!==3 ||
            !data.lengths.every(v=>Number.isInteger(v) && v>0 && v<=59999) ||
            ![0,1,2].includes(data.phase) || !Number.isFinite(data.deadline) ||
            !Number.isInteger(data.remaining) || !Number.isInteger(data.rounds)) throw Error("Invalid state")
        store.tasks = data.tasks
        store.selectedId = data.selectedId || ""
        store.lengths = data.lengths
        store.phase = data.phase
        store.rounds = data.rounds
        store.remaining = data.remaining
        store.started = !!data.started
        store.deadline = data.deadline
        store.ready = true
        store.tick()
      } catch (e) { store.error = "Cannot read saved tasks. File preserved." }
    }
    onLoadFailed: reason => {
      if (reason===FileViewError.FileNotFound) store.ready=true
      else if (path) store.error="Cannot read saved tasks"
    }
    onSaveFailed: store.error="Could not save changes"
  }
  function save() {
    if (!ready) return
    file.setText(JSON.stringify({version:1, tasks, selectedId, lengths, phase, rounds,
                                deadline, remaining, started}))
  }
  Timer { interval: 500; repeat: true; running: store.running; onTriggered: store.tick() }
  Timer { id: flash; interval: 6500 }
  function tick() {
    if (!running) return
    remaining = Math.max(0,Math.ceil((deadline-Date.now())/1000))
    if (remaining===0) advance(true)
  }
  function toggle() {
    if (running) {
      tick()
      if (!running) return
      deadline=0
    } else {
      flash.stop()
      started=true
      deadline=Date.now()+remaining*1000
    }
    save()
  }
  function reset() {
    deadline=0
    started=false
    remaining=lengths[phase]
    save()
  }
  function advance(finished) {
    const title = mode + " finished"
    if (finished && phase===0) rounds++
    phase=Logic.phaseAfter(phase,rounds,finished)
    reset()
    if (finished) {
      notice=title
      flash.restart()
      if (!bar.dndActive) Util.notify(title,mode+" is ready. Open the focus timer to start.","normal")
    }
  }
  function configure(values) {
    if (values.some(n=>!n)) return false
    const restart=values[phase]!==lengths[phase]
    lengths=values
    if (restart) reset()
    else save()
    return true
  }

  function clearDraft() { editId=""; draft=""; dayDraft=""; timeDraft="" }
  function edit(task) {
    editId=task.id
    draft=task.title
    dayDraft=task.due ? Qt.formatDateTime(new Date(task.due),"dd-MM-yyyy") : ""
    timeDraft=task.due ? Qt.formatDateTime(new Date(task.due),"HH:mm") : ""
  }
  function submit() {
    const title=draft.trim()
    if (!title) return "Enter a task"
    const due=Logic.dueDate(dayDraft,timeDraft,new Date())
    if (due<0) return "Use DD-MM-YYYY and 24-hour HH:MM"
    if (editId) {
      tasks=tasks.map(t=>t.id===editId ? Object.assign({},t,{title,due}) : t)
    } else {
      const id=Date.now().toString(36)+"-"+Math.random().toString(36).slice(2,9)
      tasks=tasks.concat([{id,title,due,done:false,archived:false}])
      if (!selectedId) selectedId=id
    }
    clearDraft()
    save()
    return ""
  }
  function select(task) {
    selectedId=selectedId===task.id ? "" : task.id
    save()
  }
  function change(task, field) {
    const next=Object.assign({},task)
    next[field]=!next[field]
    if ((next.done || next.archived) && next.id===selectedId) selectedId=""
    if (next.archived && editId===task.id) clearDraft()
    tasks=tasks.map(t=>t.id===task.id ? next : t)
    save()
  }
  function removeWhere(predicate) {
    removed=tasks.filter(predicate)
    if (!removed.length) return
    if (removed.some(t=>t.id===selectedId)) selectedId=""
    if (removed.some(t=>t.id===editId)) clearDraft()
    tasks=tasks.filter(t=>!predicate(t))
    undoTimer.restart()
    save()
  }
  Timer { id: undoTimer; interval: 8000; onTriggered: store.removed=[] }
  function undo() {
    undoTimer.stop()
    tasks=tasks.concat(removed)
    removed=[]
    save()
  }
}
