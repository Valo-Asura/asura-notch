import QtQuick
import Quickshell.Io

Item {
  id: feed
  required property var bar
  readonly property string dir: bar.stateHome + "/omarchy/notifications/"
  property real newest: 0
  property real seen: 0
  property int liveCount: 0
  property string notice: "AI update"
  property bool showing: false
  readonly property bool flash: pulse.running && unread && !bar.dndActive && !bar.sessionLocked
  readonly property bool unread: newest > Math.max(seen, bar.aiCutoff)
  Timer { id: pulse; interval: 6500 }
  function expire() { pulse.stop() }
  function refresh(rows) {
    if (!rows.length || rows[0].ts <= Math.max(newest,bar.aiCutoff)) return
    const n=rows[0], source=n.app+" "+n.summary
    const agent=/antigravity|\bagy\b/i.test(source) ? "Antigravity" : /codex/i.test(source) ? "Codex" : /chatgpt/i.test(source) ? "ChatGPT" : "AI"
    const request=/permission|review|approve|approval|input needed|needs (your|an) (input|answer|attention)|waiting for|confirm|allow\b|requires action/i.test(n.summary+" "+n.body)
    const done=/done|completed?|finished|ready|ended/i.test(n.summary+" "+n.body)
    notice=agent+" · "+(request ? "Needs you" : done ? "Finished" : "New alert")
    newest=n.ts
    if (showing) seen=newest
    if (unread && !bar.dndActive && Date.now()/1000-newest < 8) pulse.restart()
  }
  function selectRows(raw) {
    if (!raw || raw.length > 3000000) return []
    try {
      const all = JSON.parse(raw)
      if (!Array.isArray(all)) return []
      const agents = /\b(chatgpt|openai|codex|claude|anthropic|antigravity|agy|gemini|opencode|open code|copilot|omarchy agents?|cursor|ollama|perplexity|grok|ai assistant|aider|openclaw|goose|kimi|mistral|deepseek|open webui)\b/i
      return all.filter(n => {
        if (!n) return false
        const sender = String(n.app || "").replace(/[_.-]+/g," ")
        const label = String(n.summary || "").slice(0,100)
        if (/^(foot|ghostty|kitty|alacritty|terminal|wezterm|org omarchy .*)$/i.test(sender) && agents.test(label+" "+String(n.body||"").slice(0,80))) return true
        return agents.test(sender) || agents.test(String(n.source || "")) || (/^(omarchy|notify-send|notification|system|google chrome|chromium|firefox|)$/i.test(sender) &&
          (agents.test(label) || /^(chatgpt|claude|gemini)\./i.test(String(n.body || ""))))
      }).map(n => ({
        key:String(n.key || n.ts), app:String(n.source || n.app || "AI Assistant").slice(0,44),
        summary:String(n.summary || "").slice(0,170), ts:Number(n.ts) || 0,
        body:String(n.body || "").replace(/[\r\n]+/g," ").slice(0,320)
      })).sort((a,b)=>b.ts-a.ts)
    } catch(e) { return [] }
  }
  FileView {
    path: feed.bar.sessionLocked ? "" : feed.dir + "live.json"
    watchChanges: true; printErrors: false
    onFileChanged: reload()
    onLoaded: {
      const rows=feed.selectRows(text())
      feed.liveCount=rows.length
      feed.refresh(rows)
    }
    onLoadFailed: feed.liveCount=0
  }
}
