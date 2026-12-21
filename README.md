# Asura Notch

> [!WARNING]
> **EXTREMELY IN BETA**
> This custom top bar depends on Omarchy shell internals. Back up your configuration before trying it. A shell update can break the layout, keyboard focus or notification handling.

Hover over the clock to expand the notch into a dashboard. Check your music, calendar and notifications, browse wallpapers, inspect system load or catch an AI permission request without leaving the workspace.

![Dashboard with music, calendar and the vertical ASURA, असुर and 阿修羅 artwork](screenshots/dashboard.png)

## Install on Omarchy

Developed on Omarchy 4.6 with Hyprland, Quickshell and Python 3. You need an Omarchy build with `omarchy plugin add` and support for the **bar** plugin kind. This replaces the active bar while enabled. It uses your existing layout.

1. Keep a terminal open. Back up `~/.config/omarchy/shell.json` if present. Review the code before enabling it, since Omarchy runs plugins inside the shell.
2. Use the **top** bar position for the notch. If you have a separate auto-hide widget, disable it first. Keep the Omarchy menu and clock in the layout for the crown and hover target.
3. Install and enable the plugin.

```bash
omarchy plugin add https://github.com/Valo-Asura/asura-notch.git --enable
```

If you need to reposition the bar, run `omarchy bar position top`. For the transparent gaps in the screenshots use `omarchy bar background none`. Check the result with `omarchy-shell asura.bar status`.

The installer discovers one bar named `asura.bar`. The bundled workspace component styles the stock workspace slot. The stock power widget works as is. There is no need to copy widget directories or replace your shell configuration. The optional AI helper requires separate setup below.

**Already using the manual beta?** The installer refuses to overwrite an existing `asura.bar`. Back up your manual copy, switch to the built-in bar with `omarchy plugin disable asura.bar`, then move the old `asura.bar` folder outside the plugins directory. Keep any separate workspace and power plugins your layout still references. Run `omarchy-shell shell rescanPlugins` and use the install command above.

### Updates and rollback

- Update a Git installation with `omarchy plugin update asura.bar`.
- Switch back to the built-in bar with `omarchy plugin disable asura.bar`. Re-enable with `omarchy plugin enable asura.bar`.
- Remove the Git checkout with `omarchy plugin remove asura.bar`. Save any local edits first. If you changed the bar position or background, restore those settings separately.
- For development, run `omarchy plugin validate .` and `python3 -IB -m unittest discover -s tests` from the repository root.

## Controls

| Control | Action |
| --- | --- |
| Left-click the crowned skull | Toggle auto-hide. Red-orange hides the bar on occupied workspaces. White keeps it pinned. |
| Right-click or middle-click the skull | Open the Omarchy menu or launch a terminal. |
| Touch the top edge with the pointer | Reveal the hidden bar. Empty workspaces keep the bar visible. |
| Flame, landscape, monitor and butterfly | Open the dashboard, wallpaper browser, system monitor and AI telemetry. |
| Arrow keys, Home, End, Page Up and Page Down | Browse the carousel. You can also use the wheel, swipe, drag the cards or click a side preview. |
| Enter, Backspace and Escape | Open a folder or apply the preview, go up a folder, or return to the dashboard. |
| Trash button in Notifications | Dismiss live notifications and hide older items in this view. |
| Book | Open the standalone Asura Study widget. |

The carousel opens at your current background on first use. Applying a wallpaper saves its path locally in `~/.local/state/omarchy/asura-notch.json`. Browsing or a failed change leaves the last successful selection intact. If the directory disappears, the picker falls back to the theme collection. The picker reads one directory at a time and supports PNG, JPEG, WebP, BMP and AVIF where Qt has a decoder.

Opening the butterfly tab acknowledges the unread alert. Omarchy retains its own notification history. The notch briefly shows **Needs you** or **Finished** for recognized alerts and respects Do Not Disturb. It cannot approve actions.

## Local Beta 5

**Asura Study** opens from the book or the application menu. Its launcher runs the GTK 4 application in `~/Work/asura-notch/study` independently of Quickshell. The launcher uses system Python with PyGObject and Cairo. The two checklists in `~/Documents/Brain/projects/asura-study.md` accept standard Markdown tasks. Click a title to review it or tick the square to add a completion date and move to the next unchecked task. Edit the note to change the question, answer or problem details. The Neovim button opens a Python solution under `~/Work/asura-study-solutions`.

Start study measures full minutes until stopped or the widget closes. The chart uses the last seven days and daily reference goals of 180 minutes for study and 60 for the gym. The separate notch Focus timer keeps its own tasks and settings.

For [openGym](https://github.com/DuarteSantos8/openGym/blob/main/docs/MOBILE.md), pair the phone to your self-hosted server and enable finished workouts in **Settings → Integrations → Calendar feed**. Enter the private [feed link](https://github.com/DuarteSantos8/openGym/blob/main/docs/CALENDAR.md) only in the widget’s openGym dialog. Use HTTPS on the network or HTTP on localhost. The widget stores the link with secret-tool, refreshes every five minutes while open and keeps gym details in memory. Disconnect deletes the saved link. The widget opens no listening port.

**AI telemetry** reads local Omarchy agent summaries. The provider meters show the reported limit window and the left meter follows the busiest provider with a known limit. MCP names come from enabled Codex configuration. If a local gateway writes `~/.local/state/omarchy/asura-telemetry.json`, the panel accepts a current ISO timestamp in `updatedAt` and numeric `dailyUSD`, `capUSD`, `cachePercent`, `localTPS`, `cloudMs` and `errors`. Readings expire after five minutes. The bar has no billing credentials.

## Focus and to-do

Hover over the clock and choose the **stopwatch**. Click the timer face or its gear to set custom focus, break and long-break durations. Enter minutes or `MM:SS`. The defaults are 25, 5 and 15 minutes. Changing the current interval length resets it.

- Use reset, play/pause and skip below the ring. Start the next interval when ready. Four completed focus rounds earn a long break. Skipping a focus interval does not add a round.
- The collapsed notch shows the countdown in place of uptime. A new AI alert briefly takes priority. Finishing an interval shows a notice and respects Do Not Disturb.
- Type a task and press Enter or **+**. Optional due dates use `DD-MM-YYYY` and local time uses `HH:MM`. A time alone means today and a date alone means 23:59. Deadlines are labels in the list.
- Click the task name to focus on it. Check it off, edit with the pencil, or archive it. Use the broom to clear completed tasks. Undo is available for eight seconds after clearing or deleting.
- Tasks, timer settings and the running deadline stay local in `~/.local/state/omarchy/asura-focus/state.json`. This file contains task text. Keep it private.

![Focus timer and sample tasks](screenshots/focus.png)

## Gallery

These screenshots use sample wallpapers and simulated data.

![Compact wallpaper carousel with five overlapping previews](screenshots/wallpapers.png)

![System monitor and btop shortcut](screenshots/system.png)

## Optional extras

Install btop for the monitor shortcut and CLIamp for the music shortcut. Nerd Font symbols, Noto Sans Devanagari and Noto Sans CJK JP provide the icons and lettering. GPU and temperature readings depend on hardware support. The dashboard currently uses English labels.

## Optional agent notifications

The alert indicator reads local Omarchy notifications. The helper below sends fixed messages without forwarding prompts, commands or responses. Native app notifications may contain more detail. Allow desktop notifications in the apps you use.

```bash
install -Dm700 "$HOME/.config/omarchy/plugins/asura.bar/tools/asura-alert" "$HOME/.local/bin/asura-alert"
~/.local/bin/asura-alert codex-permission
~/.local/bin/asura-alert antigravity-done </dev/null
```

Merge settings into existing files, preserving any existing hooks. Review the helper before trusting it. Start fresh sessions after changing agent settings.

### Codex

For [turn completion](https://developers.openai.com/codex/config-reference/), put this top-level entry before any table in `~/.codex/config.toml`. Substitute the absolute path printed by `realpath ~/.local/bin/asura-alert`. If you use an existing notify command, integrate the helper with it first.

```toml
notify = ["/absolute/path/to/asura-alert", "codex-done"]
```

For [permission requests](https://developers.openai.com/codex/hooks/), merge this entry into `~/.codex/hooks.json`. Review the new hook in Codex if prompted.

```json
{
  "hooks": {
    "PermissionRequest": [
      {"hooks": [{"type": "command", "command": "\"$HOME/.local/bin/asura-alert\" codex-permission", "timeout": 5}]}
    ]
  }
}
```

### Antigravity

Enable `"notifications": true` in `~/.gemini/antigravity-cli/settings.json` for [CLI notifications](https://antigravity.google/docs/cli/reference/). Permission alerts rely on native notifications. For [Stop events](https://antigravity.google/docs/hooks/), merge this group into `~/.gemini/config/hooks.json`. The bridge skips events identified as CLI events to reduce duplicate alerts.

```json
{
  "asura-notch": {
    "Stop": [
      {"type": "command", "command": "\"$HOME/.local/bin/asura-alert\" antigravity-done", "timeout": 5}
    ]
  }
}
```

## Inspiration and credits

- [Ambxst by Axenide](https://github.com/Axenide/Ambxst) inspired the expanding dashboard, its side tabs and the system monitor.
- [Omarchy](https://github.com/basecamp/omarchy) provides the shell, bar and widgets that Asura extends. See the [Omarchy license](licenses/omarchy.txt).
- The crowned skull integrates edge behavior adapted from [Dock-style Bar Auto-hide by arielhernandezmusa](https://github.com/arielhernandezmusa/omarchy-bar-autohide). See its [license](licenses/auto-hide.txt).
- The flame and butterfly-in-hand line icons were drawn for Asura from visual references. The notification artwork belongs to its respective creator and is separate from the upstream code licenses.
