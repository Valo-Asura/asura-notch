// Local-date helpers for the bar calendar. Kept separate so tests stay free of Quickshell imports.
function sameMonth(a, b) {
  return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth()
}

function isViewingCurrent(today, month) {
  return sameMonth(today, month)
}

function rolledMonth(today, month, now) {
  if (!isViewingCurrent(today, month)) return month
  return new Date(now.getFullYear(), now.getMonth(), 1, 12)
}

function nextMidnightDelay(today, now) {
  const next = new Date(today.getFullYear(), today.getMonth(), today.getDate() + 1, 0, 0, 1)
  return Math.max(1000, next.getTime() - now.getTime())
}
