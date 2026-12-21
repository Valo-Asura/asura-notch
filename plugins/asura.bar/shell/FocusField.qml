import QtQuick

Rectangle {
  id: field
  required property string hint
  property alias value: input.text
  property alias limit: input.maximumLength
  property alias editor: input
  signal accepted()
  signal edited(string value)
  color: input.activeFocus ? "#302724" : "#242426"
  radius: 11
  height: 37
  border.width: 1
  border.color: input.activeFocus ? "#eb9776" : "#393536"
  function activate() { input.forceActiveFocus(); input.selectAll() }
  IslandText {
    anchors.fill: parent; anchors.margins: 9
    text: field.hint; color: "#b2a5a1"; font.pixelSize: 12
    horizontalAlignment: Text.AlignLeft; verticalAlignment: Text.AlignVCenter
    visible: !input.text
  }
  TextInput {
    id: input
    anchors.fill: parent; leftPadding: 9; rightPadding: 8
    verticalAlignment: TextInput.AlignVCenter
    clip: true; selectByMouse: true; activeFocusOnTab: true
    color: "#fff1e7"; selectionColor: "#a74f38"; selectedTextColor: "white"
    font.family: "Adwaita Sans"; font.pixelSize: 14
    Accessible.name: field.hint
    onTextEdited: field.edited(text)
    onAccepted: field.accepted()
  }
}
