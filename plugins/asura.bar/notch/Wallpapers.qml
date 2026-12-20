import QtQuick
import QtQuick.Effects
import Qt.labs.folderlistmodel
import Quickshell.Widgets
import qs.Commons

Item {
  id: gallery
  required property var bar
  required property var island
  focus: true
  function selectIndex(n) {
    if (!grid.count) return
    const idx=Math.max(0,Math.min(grid.count-1,n))
    grid.currentIndex=idx
    grid.positionViewAtIndex(idx,GridView.Contain)
    const file=String(files.get(idx,"filePath") || "")
    if (files.isFolder(idx)) selection=""
    else choose(file)
  }
  Keys.onPressed: event => {
    const i=Math.max(0,grid.currentIndex)
    switch (event.key) {
      case Qt.Key_Left: selectIndex(i-1); break
      case Qt.Key_Right: selectIndex(i+1); break
      case Qt.Key_Up: selectIndex(i-3); break
      case Qt.Key_Down: selectIndex(i+3); break
      case Qt.Key_Home: selectIndex(0); break
      case Qt.Key_End: selectIndex(grid.count-1); break
      case Qt.Key_PageUp: selectIndex(i-12); break
      case Qt.Key_PageDown: selectIndex(i+12); break
      case Qt.Key_Backspace: visit(path.slice(0,path.lastIndexOf("/"))||"/"); break
      case Qt.Key_Escape: island.tab=0; break
      case Qt.Key_Return:
      case Qt.Key_Enter:
        if (!grid.count || event.isAutoRepeat) break
        if (files.isFolder(i)) visit(String(files.get(i,"filePath")))
        else if (selection && preview.status===Image.Ready) bar.applyWallpaper(selection)
        else selectIndex(i)
        break
      default: event.accepted=false; return
    }
    event.accepted=true
  }
  readonly property string collection: bar.stateHome + "/omarchy/current/theme/backgrounds"
  readonly property string custom: bar.omarchyConfigDir + "/backgrounds"
  readonly property string path: bar.wallpaperFolder || collection
  Component.onCompleted: { if (!bar.applyingPaper) bar.wallpaperMessage=""; Qt.callLater(()=>gallery.forceActiveFocus()) }
  property string selection: ""
  readonly property string displayPath: path === collection ? "Theme wallpapers" : path === custom ? "My wallpapers" :
     (path === bar.home || path.startsWith(bar.home+"/") ? "~"+path.slice(bar.home.length) : path)
  function visit(path) {
    if (!path || path.charAt(0) !== "/") return
    selection = ""
    bar.wallpaperFolder=path
    if (!bar.applyingPaper) bar.wallpaperMessage=""
    grid.positionViewAtBeginning()
  }
  function choose(file) {
    if (bar.applyingPaper) return
    bar.wallpaperMessage=""
    selection=file
  }
  FolderListModel {
    id: files
    folder: Util.fileUrl(gallery.path)
    nameFilters: ["*.png","*.jpg","*.jpeg","*.webp","*.bmp","*.avif"]
    caseSensitive: false
    sortCaseSensitive: false
    showDirs: true; showDirsFirst: true
    showHidden: false; showOnlyReadable: true
    showDotAndDotDot: false
    sortField: FolderListModel.Name
  }
  readonly property bool validFolder: decodeURIComponent(files.folder.toString().slice(7)).replace(/\/$/, "") === gallery.path.replace(/\/$/, "")
  Rectangle {
    x: 0; y: 6; width: 838; height: parent.height-12; radius: 25; color: "#1e1e20"
    IslandText { x: 17; y: 16; text: "Wallpapers"; font.bold: true; font.pixelSize: 20 }
    Row {
      anchors.right: parent.right; anchors.rightMargin: 13; y: 10; spacing: 6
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
          selected: gallery.path===modelData.path
          onInvoked: gallery.visit(modelData.path)
        }
      }
    }
    Rectangle {
      x: 12; y: 54; width: 518; height: parent.height-67; radius: 21; color: "#151517"
      Action {
        x: 9; y: 8; title: "Up"; glyph: "󰁝"; height: 28; enabled: gallery.path!=="/"
        onInvoked: gallery.visit(gallery.path.slice(0,gallery.path.lastIndexOf("/")) || "/")
      }
      IslandText { x: 87; y: 13; width: 403; text: gallery.displayPath; font.pixelSize: 13; color: "#cfc1b6"; horizontalAlignment: Text.AlignLeft; elide: Text.ElideLeft }
      GridView {
        id: grid
        x: 8; y: 44; width: 498; height: parent.height-52; clip: true
        keyNavigationEnabled: false
        onCountChanged: { if (count && currentIndex<0) currentIndex=0 }
        cellWidth: 166; cellHeight: 113; cacheBuffer: 115
        boundsBehavior: Flickable.StopAtBounds
        WheelHandler {
          target: null
          acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
          onWheel: event => {
            const dy=event.pixelDelta.y || event.angleDelta.y*.75
            grid.contentY=Math.max(grid.originY,Math.min(grid.originY+grid.contentHeight-grid.height,grid.contentY-dy))
            event.accepted=true
          }
        }
        model: gallery.validFolder ? files : null
        delegate: Item {
          id: tile
          required property int index
          required property string filePath
          required property string fileName
          required property bool fileIsDir
          width: grid.cellWidth; height: grid.cellHeight
          readonly property bool selected: tile.index===grid.currentIndex
          Rectangle {
            x: 2; y: 2; width: 162; height: 109; radius: 12
            color: tile.selected ? "#ed9676" : hover.hovered ? "#9a6d5f" : "#2a292a"
            ClippingRectangle {
              anchors.fill: parent; anchors.margins: 2; radius: 10; color: "#252527"
              Image {
                anchors.fill: parent
                visible: !tile.fileIsDir
                source: tile.fileIsDir ? "" : Util.fileUrl(tile.filePath)
                sourceSize: Qt.size(340,224)
                asynchronous: true; autoTransform: true; fillMode: Image.PreserveAspectCrop
              }
              IslandText {
                anchors.centerIn: parent; anchors.verticalCenterOffset: -9
                visible: tile.fileIsDir; font.family: Style.font.family; font.pixelSize: 37
                text: "󰉋"; color: "#df9879"
              }
              Rectangle {
                anchors.bottom: parent.bottom; width: parent.width; height: 26
                color: "#ca151517"
                IslandText { anchors.centerIn: parent; width: parent.width-12; font.pixelSize: 12; text: tile.fileName }
              }
            }
          }
          HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: tile.fileIsDir ? gallery.visit(tile.filePath) : gallery.selectIndex(tile.index) }
        }
      }
      MouseArea {
        id: track
        x: parent.width-15; y: 44; width: 15; height: grid.height
        enabled: grid.contentHeight>grid.height
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        property real grab: 0
        readonly property real travel: Math.max(1,height-thumb.height)
        readonly property real overflow: Math.max(1,grid.contentHeight-grid.height)
        function scroll(y) { grid.contentY=grid.originY + Math.max(0,Math.min(1,(y-grab)/travel))*overflow }
        onPressed: mouse => {
          grab=mouse.y>=thumb.y && mouse.y<=thumb.y+thumb.height ? mouse.y-thumb.y : thumb.height/2
          scroll(mouse.y)
        }
        onPositionChanged: mouse => { if(pressed) scroll(mouse.y) }
        onWheel: event => {
          grid.contentY=grid.originY+Math.max(0,Math.min(overflow,grid.contentY-grid.originY-(event.pixelDelta.y || event.angleDelta.y*.75)))
          event.accepted=true
        }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; height: parent.height; width: 4; radius: 2; color: "#332b2b" }
        Rectangle {
          id: thumb
          visible: track.enabled
          y: track.travel*(grid.contentY-grid.originY)/track.overflow
          anchors.horizontalCenter: parent.horizontalCenter
          width: track.containsMouse || track.pressed ? 8 : 5
          radius: 4; height: Math.max(24,grid.visibleArea.heightRatio*track.height)
          color: track.containsMouse || track.pressed ? "#ffb595" : "#de8768"
        }
      }
      IslandText {
        anchors.centerIn: parent; anchors.verticalCenterOffset: 18; visible: files.count===0 || !gallery.validFolder
        text: files.status===FolderListModel.Loading ? "Loading…" : "No pictures or folders here. Try Up or Browse."
        font.pixelSize: 13; color: "#b6aca4"
      }
    }
    Rectangle {
      x: 540; y: 54; width: 285; height: parent.height-67; radius: 21; color: "#151517"
      ClippingRectangle {
        x: 9; y: 9; width: 267; height: parent.height-128; radius: 17; color: "#292829"
        Image {
          id: softCover
          anchors.fill: parent; visible: false; source: preview.source
          sourceSize: Qt.size(220,280); autoTransform: true
          fillMode: Image.PreserveAspectCrop; asynchronous: true; cache: false
        }
        MultiEffect {
          anchors.fill: parent; source: softCover; blurEnabled: true; blur: 1; blurMax: 42
          autoPaddingEnabled: false; opacity: .47
        }
        Image {
          id: preview
          anchors.fill: parent; sourceSize: Qt.size(620,390); fillMode: Image.PreserveAspectFit
          asynchronous: true; autoTransform: true; cache: false
          source: Util.fileUrl(gallery.selection || gallery.bar.stateHome+"/omarchy/current/background")
        }
        IslandText { anchors.centerIn: parent; visible: preview.status===Image.Error; text: "Preview unavailable" }
      }
      IslandText { x: 15; y: parent.height-104; width: 255; font.bold: true; text: gallery.selection ? gallery.selection.split("/").pop() : "Current wallpaper" }
      IslandText { x: 15; y: parent.height-81; width: 255; font.pixelSize: 12; color: "#c4afa3"; text: gallery.bar.wallpaperMessage || (gallery.selection ? "Preview" : "Arrows to browse  ·  Enter to select") }
      Action {
        x: 12; y: parent.height-47; width: 261; selected: true; title: "Set wallpaper"; glyph: "󰄬"
        enabled: gallery.selection!=="" && !gallery.bar.applyingPaper && preview.status===Image.Ready
        onInvoked: gallery.bar.applyWallpaper(gallery.selection)
      }
    }
  }
}
