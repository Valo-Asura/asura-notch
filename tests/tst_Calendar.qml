import QtQuick
import QtTest
import "../plugins/asura.bar/shell/CalendarLogic.js" as Calendar

TestCase {
  name: "CalendarLogic"
  function test_current_month_check() {
    compare(Calendar.isViewingCurrent(new Date(2026,11,31,12),new Date(2026,11,1,12)),true)
    compare(Calendar.isViewingCurrent(new Date(2026,11,31,12),new Date(2027,0,1,12)),false)
  }
  function test_midnight_rolls_current_month_view() {
    const today = new Date(2026,11,31,23,59)
    const month = new Date(2026,11,1,12)
    const next = Calendar.rolledMonth(today,month,new Date(2027,0,1,0,0,1))
    compare(next.getFullYear(),2027)
    compare(next.getMonth(),0)
    compare(next.getDate(),1)
  }
  function test_midnight_within_same_month_keeps_month_start() {
    const today = new Date(2026,11,30,23,59)
    const month = new Date(2026,11,1,12)
    const next = Calendar.rolledMonth(today,month,new Date(2026,11,31,0,0,1))
    compare(next.getFullYear(),2026)
    compare(next.getMonth(),11)
    compare(next.getDate(),1)
  }
  function test_midnight_preserves_browsed_month() {
    const today = new Date(2026,11,31,23,59)
    const month = new Date(2026,10,1,12)
    const next = Calendar.rolledMonth(today,month,new Date(2027,0,1,0,0,1))
    compare(next.getFullYear(),2026)
    compare(next.getMonth(),10)
    compare(next.getDate(),1)
  }
  function test_next_midnight_delay() {
    const today = new Date(2026,11,31,12)
    const now = new Date(2026,11,31,20,0,0)
    const expected = new Date(2027,0,1,0,0,1).getTime()-now.getTime()
    compare(Calendar.nextMidnightDelay(today,now),expected)
    compare(Calendar.nextMidnightDelay(today,new Date(2027,0,2,0,0,0)),1000)
  }
}
