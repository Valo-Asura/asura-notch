// Times are local for input and absolute milliseconds for persistence.
function clock(seconds) {
  const value = Math.max(0, Math.ceil(seconds))
  return String(Math.floor(value / 60)).padStart(2, "0") + ":" + String(value % 60).padStart(2, "0")
}

function duration(text) {
  const match = /^(\d{1,3})(?::([0-5]\d))?$/.exec(text.trim())
  if (!match) return 0
  const seconds = Number(match[1]) * 60 + Number(match[2] || 0)
  return seconds > 0 && seconds <= 59999 ? seconds : 0
}

function dueDate(day, time, today) {
  day = day.trim()
  time = time.trim()
  if (!day && !time) return 0
  const d = /^(\d{1,2})[-./](\d{1,2})[-./](\d{4})$/.exec(day)
  const t = /^(\d{1,2}):([0-5]\d)$/.exec(time)
  if ((day && !d) || (time && !t)) return -1
  const year = d ? Number(d[3]) : today.getFullYear()
  const month = d ? Number(d[2])-1 : today.getMonth()
  const date = d ? Number(d[1]) : today.getDate()
  const hour = t ? Number(t[1]) : 23
  const minute = t ? Number(t[2]) : 59
  const due = new Date(year, month, date, hour, minute)
  if (due.getFullYear() !== year || due.getMonth() !== month || due.getDate() !== date ||
      due.getHours() !== hour || due.getMinutes() !== minute || due.getTime() <= 0) return -1
  return due.getTime()
}

function phaseAfter(phase, rounds, finished) {
  if (phase !== 0) return 0
  return finished && rounds % 4 === 0 ? 2 : 1
}

function urgency(task, now) {
  if (task.done) return "Done"
  if (!task.due) return ""
  const delta = task.due - now
  if (delta <= -60000) return "Overdue"
  if (delta <= 0) return "Due now"
  return delta <= 3600000 ? "Due soon" : ""
}
