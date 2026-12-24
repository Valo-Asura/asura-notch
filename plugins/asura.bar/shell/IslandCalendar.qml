import QtQuick
import qs.Commons as Commons
import "CalendarLogic.js" as Calendar

Rectangle {
  id: calendar
  required property var strings
  property date today: new Date()
  property date month: new Date(today.getFullYear(), today.getMonth(), 1, 12)
  readonly property real nextMidnightIn: Calendar.nextMidnightDelay(today, new Date())
  readonly property var locale: Qt.locale(Commons.I18n.formatLocale)
  readonly property int offset: (month.getDay() + 6) % 7
  readonly property bool thisMonth: today.getFullYear() === month.getFullYear() && today.getMonth() === month.getMonth()
  readonly property int todayIndex: thisMonth ? offset + today.getDate() - 1 : -1
  function shift(n) { month = new Date(month.getFullYear(), month.getMonth() + n, 1, 12) }
  function refreshToday(now) {
    now = now || new Date()
    month = Calendar.rolledMonth(today, month, now)
    today = now
  }
  Timer {
    id: midnight
    interval: calendar.nextMidnightIn
    running: true
    repeat: false
    onTriggered: {
      calendar.refreshToday()
      interval = calendar.nextMidnightIn
      restart()
    }
  }
  radius: 24
  color: "#151517"
  border.color: "#2d2c2a"
  border.width: 4

  Rectangle {
    x: 9; y: 8; width: parent.width - 86; height: 33
    radius: 16; color: "#222224"
    IslandText {
      anchors.fill: parent
      text: calendar.month.toLocaleDateString(calendar.locale, "MMMM yyyy")
      font.bold: true
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: calendar.month = new Date(calendar.today.getFullYear(), calendar.today.getMonth(), 1, 12) }
  }
  IslandButton {
    x: parent.width - 74; y: 8; width: 31; height: 33
    glyph: "󰅁"; label: calendar.strings.t("previousMonth"); glyphSize: 18
    onInvoked: calendar.shift(-1)
  }
  IslandButton {
    x: parent.width - 40; y: 8; width: 31; height: 33
    glyph: "󰅂"; label: calendar.strings.t("nextMonth"); glyphSize: 18
    onInvoked: calendar.shift(1)
  }
  Rectangle {
    x: 4; y: 44; width: parent.width - 8; height: parent.height - 48
    color: "#1b1b1d"; radius: 16
    readonly property real cell: (width - 12) / 7
    readonly property real rowSize: (height - 13) / 7
    id: page
    Rectangle {
      visible: calendar.thisMonth
      x: 6; width: parent.width - 12; height: page.rowSize
      y: 6 + (1 + Math.floor(calendar.todayIndex / 7)) * page.rowSize
      radius: height / 2; color: "#302c29"
    }
    Repeater {
      model: 49
      Item {
        id: day
        required property int index
        readonly property bool header: index < 7
        readonly property date dateValue: new Date(calendar.month.getFullYear(), calendar.month.getMonth(), index - 6 - calendar.offset, 12)
        readonly property bool current: !header && index - 7 === calendar.todayIndex
        x: 6 + (index % 7) * page.cell; y: 6 + Math.floor(index / 7) * page.rowSize
        width: page.cell; height: page.rowSize
        Rectangle {
          visible: day.current
          anchors.centerIn: parent
          width: day.height - 3; height: width; radius: width / 2; color: "#d97856"
        }
        IslandText {
          anchors.fill: parent
          font.pixelSize: 13
          font.bold: day.current || day.header
          color: day.header ? "#bbb0a4" : day.current ? "#271812" : day.dateValue.getMonth() === calendar.month.getMonth() ? "#efe5d9" : "#635e58"
          text: day.header ? calendar.locale.dayName((day.index + 1) % 7, Locale.ShortFormat).slice(0, 2) : Commons.I18n.formatNumber(day.dateValue.getDate())
        }
      }
    }
  }
}
