import QtQuick
import QtTest
import "../plugins/asura.bar/panel/FocusLogic.js" as Logic

TestCase {
  name: "FocusLogic"
  function test_durations() {
    compare(Logic.duration("25"),1500)
    compare(Logic.duration("00:01"),1)
    compare(Logic.duration("04:15"),255)
    compare(Logic.clock(Logic.duration("120:07")),"120:07")
    for (const invalid of ["","00:00","1:60","-1","1200","1:2","1.5"])
      compare(Logic.duration(invalid),0)
  }
  function test_local_dates() {
    const today=new Date(2026,11,21,13,20)
    compare(Logic.dueDate("","",today),0)
    compare(Logic.dueDate("","14:30",today),new Date(2026,11,21,14,30).getTime())
    compare(Logic.dueDate("29-02-2028","",today),new Date(2028,1,29,23,59).getTime())
    compare(Logic.dueDate("29-02-2026","",today),-1)
    compare(Logic.dueDate("30-02-2028","",today),-1)
    compare(Logic.dueDate("25-12-2026","24:01",today),-1)
  }
  function test_deadline_labels() {
    const now=Date.now()
    compare(Logic.urgency({due:now-70000},now),"Overdue")
    compare(Logic.urgency({due:now},now),"Due now")
    compare(Logic.urgency({due:now+60000},now),"Due soon")
    compare(Logic.urgency({due:now-70000,done:true},now),"Done")
    compare(Logic.urgency({due:0},now),"")
  }
  function test_rounds() {
    compare(Logic.phaseAfter(0,1,true),1)
    compare(Logic.phaseAfter(0,4,true),2)
    compare(Logic.phaseAfter(0,4,false),1)
    compare(Logic.phaseAfter(1,3,true),0)
    compare(Logic.phaseAfter(2,4,true),0)
  }
}
