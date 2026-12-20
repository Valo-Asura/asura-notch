import QtQuick
import Quickshell.Widgets
import Quickshell.Io
import qs.Commons

Item {
  id: gallery
  required property var bar
  required property var island
  focus: true
  readonly property string collection: bar.stateHome + "/omarchy/current/theme/backgrounds"
  readonly property string custom: bar.omarchyConfigDir + "/backgrounds"
  property string path: ""
  property var items: []
  property string folderError: ""
  readonly property string displayPath: path === collection ? "Theme wallpapers" : path === custom ? "My wallpapers" :
    (path === bar.home || path.startsWith(bar.home+"/") ? "~"+path.slice(bar.home.length) : path)
  readonly property int count: items.length
  property int currentIndex: 0
  readonly property bool isFolder: !!items[currentIndex] && items[currentIndex][1]
  readonly property string filename: items[currentIndex] ? items[currentIndex][0] : ""
  readonly property string selection: filename ? absolute(filename) : ""
  function absolute(name) { return (path === "/" ? "" : path) + "/" + name }
  readonly property bool available: !!selection && !scan.running && !bar.applyingPaper &&
    (isFolder || preview.status === Image.Ready)
  // A small fixed set of delegates keeps large collections inexpensive.
  property int cursor: 0
  property real position: 0
  function wrap(n, size) { return ((n % size) + size) % size }
  function parentOf(s) { return s.slice(0,s.lastIndexOf("/")) || "/" }
  function selectIndex(index) {
    if (!count || bar.applyingPaper) return
    const next = Math.max(0,Math.min(count-1,index))
    let delta = next-currentIndex
    if (count >= 5 && Math.abs(delta)>count/2) delta -= Math.sign(delta)*count
    currentIndex = next
    cursor += delta
    slide.stop()
    if (Math.abs(cursor-position)>3) position = cursor
    else { slide.to = cursor; slide.start() }
    bar.wallpaperMessage = ""
    folderError = ""
  }
  function move(by) {
    if (count) selectIndex(count >= 5 ? wrap(currentIndex+by,count) : currentIndex+by)
  }
  function accept() {
    if (!available) return
    if (isFolder) visit(selection)
    else bar.applyWallpaper(selection)
  }
  function visit(dir) {
    if (dir && !dir.startsWith("/") || scan.running || bar.applyingPaper) return
    folderError = ""
    bar.wallpaperMessage = ""
    const helper = decodeURIComponent(Qt.resolvedUrl("wallpapers.py").toString().slice(7))
    scan.command = ["/usr/bin/python3", "-IB", helper, dir, bar.lastWallpaper || "", bar.stateHome]
    scan.running = true
  }
  function loadListing(data) {
    if (data.error || !Array.isArray(data.items)) { folderError="Folder unavailable"; return }
    slide.stop()
    items = []
    path = data.folder
    position = cursor = currentIndex = data.selected
    items = data.items
  }
  Process {
    id: scan
    stdout: StdioCollector {
      onStreamFinished: {
        try { gallery.loadListing(JSON.parse(text)) }
        catch (err) { gallery.folderError = "Could not load wallpapers" }
      }
    }
  }
  Component.onCompleted: {
    visit("")
    Qt.callLater(() => gallery.forceActiveFocus())
  }
  NumberAnimation {
    id: slide; target: gallery; property: "position"
    duration: Style.duration(235); easing.type: Easing.OutCubic
  }
  Keys.onPressed: event => {
    switch (event.key) {
      case Qt.Key_Left: case Qt.Key_Up: move(-1); break
      case Qt.Key_Right: case Qt.Key_Down: move(1); break
      case Qt.Key_Home: selectIndex(0); break
      case Qt.Key_End: selectIndex(count-1); break
      case Qt.Key_PageUp: selectIndex(currentIndex-5); break
      case Qt.Key_PageDown: selectIndex(currentIndex+5); break
      case Qt.Key_Backspace: visit(parentOf(path)); break
      case Qt.Key_Escape: island.tab=0; break
      case Qt.Key_Return: case Qt.Key_Enter: if (!event.isAutoRepeat) accept(); break
      default: event.accepted=false; return
    }
    event.accepted=true
  }
  Image {
    id: preview; visible: false; asynchronous: true; autoTransform: true
    sourceSize: Qt.size(680,432)
    source: gallery.selection && !gallery.isFolder ? Util.fileUrl(gallery.selection) : ""
  }
  Rectangle {
    x: 0; y: 6; width: parent.width; height: 49; radius: 20; color: "#202022"
    IslandText { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "Wallpapers"; font.bold: true; font.pixelSize: 19 }
    Row {
      anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 6
      Repeater {
        model: [
          {title:"Collection", icon:"󰋩", path:gallery.collection},
          {title:"Custom", icon:"󰉋", path:gallery.custom},
          {title:"Pictures", icon:"󰈟", path:gallery.bar.home+"/Pictures"},
          {title:"Downloads", icon:"󰇚", path:gallery.bar.home+"/Downloads"},
          {title:"Browse", icon:"󰝰", path:gallery.bar.home}
        ]
        Action {
          required property var modelData
          title: modelData.title; glyph: modelData.icon
          border.width: gallery.path===modelData.path ? 1.4 : 0
          border.color: "#e99a7c"
          onInvoked: gallery.visit(modelData.path)
        }
      }
    }
  }
  Action {
    x: 16; y: 62; title: "Up"; glyph: "󰁝"; height: 27
    enabled: gallery.path!=="/"
    onInvoked: gallery.visit(gallery.parentOf(gallery.path))
  }
  IslandText {
    x: 101; y: 67; width: parent.width-120; text: gallery.displayPath
    font.pixelSize: 13; color: "#cfc1b6"; horizontalAlignment: Text.AlignLeft; elide: Text.ElideLeft
  }
  Item {
    id: deck
    y: 91; width: parent.width; height: 201; clip: true
    WheelHandler {
      target: null
      acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
      property real accumulated: 0
      onWheel: event => {
        const p=event.pixelDelta, a=event.angleDelta
        const delta = p.x || p.y ? (Math.abs(p.x)>Math.abs(p.y) ? p.x : p.y)*2 : Math.abs(a.x)>Math.abs(a.y) ? a.x : a.y
        if (delta*accumulated<0) accumulated=0
        accumulated+=delta
        if (Math.abs(accumulated)>=100) { gallery.move(-Math.sign(accumulated)); accumulated=0 }
        event.accepted=true
      }
    }
    DragHandler {
      target: null
      property int steps: 0
      onActiveChanged: steps=0
      onActiveTranslationChanged: {
        if (!active) return
        const next = Math.round(activeTranslation.x/90)
        if (next!==steps) { gallery.move(steps-next); steps=next }
      }
    }
    Repeater {
      model: gallery.count ? 7 : 0
      delegate: Item {
        id: card
        required property int index
        // Recycle a card only when it has moved beyond both visible neighbours.
        readonly property int first: Math.round(gallery.position)-3
        readonly property int logical: first + gallery.wrap(index-first,7)
        readonly property int fileIndex: gallery.count>=5 ? gallery.wrap(logical,gallery.count) : logical
        readonly property real offset: logical-gallery.position
        readonly property real distance: Math.abs(offset)
        readonly property bool valid: fileIndex>=0 && fileIndex<gallery.count && distance<3
        readonly property bool directory: valid && gallery.items[fileIndex][1]
        readonly property string file: valid ? gallery.absolute(gallery.items[fileIndex][0]) : ""
        readonly property real near: Math.max(0,1-distance)
        readonly property real far: Math.max(0,distance-1)
        visible: valid
        z: 4-distance
        width: 198 + 68*near - 56*far
        height: width*.635
        x: (deck.width-width)/2 + Math.sign(offset)*(181*Math.min(1,distance)+150*far)
        y: (deck.height-height)/2
        opacity: Math.min(1,3-distance)
        Rectangle {
          anchors.fill: parent; radius: 15; color: card.near>.6 || over.hovered ? "#ed9a7c" : "#494145"
          ClippingRectangle {
            anchors.fill: parent; anchors.margins: 1+1.4*card.near; radius: 13
            color: "#282628"
            Image {
              id: picture
              anchors.fill: parent
              source: card.file && !card.directory ? Util.fileUrl(card.file) : ""
              sourceSize: Qt.size(680,432)
              asynchronous: true; autoTransform: true
              fillMode: Image.PreserveAspectCrop
            }
            IslandText {
              visible: card.directory || picture.status===Image.Error
              anchors.centerIn: parent; font.family: Style.font.family; font.pixelSize: 35
              text: card.directory ? "󰉋" : "󰋩"; color: "#efa181"
            }
            Rectangle {
              anchors.fill: parent; color: "#0d0b10"
              opacity: over.hovered ? 0 : Math.min(.36,card.distance*.15)
            }
          }
        }
        Accessible.role: Accessible.Button
        Accessible.name: file.slice(file.lastIndexOf("/")+1)
        function choose() {
          if (fileIndex!==gallery.currentIndex) gallery.selectIndex(fileIndex)
          else if (directory) gallery.accept()
        }
        Accessible.onPressAction: choose()
        HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: card.choose() }
      }
    }
    IslandText {
      anchors.centerIn: parent
      visible: gallery.count===0
      text: scan.running ? "Loading…" : "No pictures or folders here. Try Up or Browse."
      color: "#bfafa4"
    }
  }
  Rectangle {
    x: 0; y: 297; width: parent.width; height: 59; radius: 20; color: "#202022"
    IslandText {
      x: 17; y: 10; width: 322; horizontalAlignment: Text.AlignLeft
      font.pixelSize: 14; font.bold: true; text: gallery.filename || "Wallpapers"
    }
    IslandText {
      x: 17; y: 32; width: 322; horizontalAlignment: Text.AlignLeft
      font.pixelSize: 12; color: "#bcaea5"
      text: gallery.folderError || gallery.bar.wallpaperMessage || (preview.status===Image.Error ?
        "Preview unavailable" : "Arrows to browse  ·  Enter to select")
    }
    Row {
      anchors.centerIn: parent
      Repeater {
        model: Math.min(5, gallery.count)
        delegate: Item {
          required property int index
          readonly property int offset: gallery.count>=5 ? index-2 : index-gallery.currentIndex
          width: 16; height: 32
          Rectangle {
            anchors.centerIn: parent
            width: parent.offset===0 ? 9 : 6; height: width; radius: width/2
            color: parent.offset===0 || dotHover.hovered ? "#ee997a" : "#695b58"
          }
          HoverHandler { id: dotHover; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: gallery.move(parent.offset) }
        }
      }
    }
    Action {
      anchors.right: parent.right; anchors.rightMargin: 15; anchors.verticalCenter: parent.verticalCenter
      selected: true; title: gallery.isFolder ? "Open folder" : "Set wallpaper"; glyph: gallery.isFolder ? "󰉋" : "󰄬"
      enabled: gallery.available
      onInvoked: gallery.accept()
    }
  }
}
