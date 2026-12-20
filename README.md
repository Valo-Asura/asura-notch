# Asura Notch

> [!WARNING]
> **EXTREMELY IN BETA**
> This custom top bar depends on Omarchy shell internals. Back up your configuration before trying it. A shell update can break the layout, keyboard focus or notification handling.

Hover over the clock to expand the notch into a dashboard. Check your music, calendar and notifications, browse wallpapers, inspect system load or catch an AI permission request without leaving the workspace.

![Dashboard with music, calendar and the vertical ASURA, असुर and 阿修羅 artwork](screenshots/dashboard.png)

## Controls

| Control | Action |
| --- | --- |
| Left-click the crowned skull | Toggle auto-hide. Red-orange hides the bar on occupied workspaces. White keeps it pinned. |
| Right-click or middle-click the skull | Open the Omarchy menu or launch a terminal. |
| Touch the top edge with the pointer | Reveal the hidden bar. Empty workspaces keep the bar visible. |
| Flame, landscape, monitor and butterfly | Open the dashboard, wallpaper browser, system monitor and AI inbox. |
| Arrow keys, Home, End, Page Up and Page Down | Move through the wallpaper grid. Scroll with the wheel or drag the thumb. |
| Enter, Backspace and Escape | Open a folder or apply the preview, go up a folder, or return to the dashboard. |
| Trash button in Notifications | Dismiss live notifications and hide older items in this view. |
| Clear all in AI Assistant | Clear the AI view and its unread indicator. |

The two views keep separate timestamps. Omarchy retains its own notification history. The notch briefly shows **Needs you** or **Finished** for recognized alerts and respects Do Not Disturb. It cannot approve actions.

## Gallery

These screenshots use sample wallpapers and simulated data.

![Taller wallpaper browser with a three-column grid and a large preview](screenshots/wallpapers.png)

![System monitor and btop shortcut](screenshots/system.png)

![AI Assistant with sample permission and completion alerts](screenshots/assistant.png)

## Try it on Omarchy

Developed on Omarchy 4.6 with Hyprland and Quickshell. The plugins use Omarchy's built-in widgets, notification service and wallpaper commands. Use Python 3 for the system metrics and alert bridge. Install btop for the monitor shortcut and Nerd Font symbols, Noto Sans Devanagari and Noto Sans CJK JP for the icons and lettering.

1. Back up `~/.config/omarchy/shell.json` and `~/.config/omarchy/plugins/` somewhere outside the plugins directory. Keep a terminal open for recovery.
2. From a clone of this repository, validate and copy the three plugin folders. This example stops if any destination already exists.

```bash
(
  set -eu
  dest="$HOME/.config/omarchy/plugins"
  mkdir -p "$dest"
  for plugin in plugins/asura.*; do
    omarchy plugin validate "$plugin"
    test ! -e "$dest/${plugin##*/}" && test ! -L "$dest/${plugin##*/}" || exit 1
  done
  cp -R plugins/asura.* "$dest/"
)
```

3. Merge this example into the **bar** section of `~/.config/omarchy/shell.json`. Keep other top-level settings and any extra widgets you need. The menu slot supplies the skull. Remove the standalone auto-hide widget from the layout to avoid running two controllers.

```json
{
  "bar": {
    "id": "asura.bar",
    "position": "top",
    "background": "none",
    "layout": {
      "left": [{"id": "omarchy.menu"}, {"id": "asura.workspaces"}],
      "centerBegin": [{"id": "omarchy.indicators"}],
      "center": [{"id": "omarchy.clock"}],
      "centerEnd": [{"id": "omarchy.weather"}],
      "right": [{"id": "omarchy.tray"}, {"id": "omarchy.bluetooth"}, {"id": "omarchy.audio"}, {"id": "omarchy.network"}, {"id": "asura.power"}],
      "tray": []
    }
  }
}
```

4. Run `omarchy-shell shell reloadPlugins`, then check `omarchy-shell asura.bar status`. To roll back, restore the previous bar settings, move the three newly installed directories outside the plugins folder and reload plugins again.

## Optional agent notifications

The AI inbox reads local Omarchy notifications. The helper below sends fixed messages without forwarding prompts, commands or responses. Native app notifications may contain more detail. Allow desktop notifications in the apps you use.

```bash
install -Dm700 tools/asura-alert "$HOME/.local/bin/asura-alert"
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

## Credits

Built on [Omarchy](https://github.com/basecamp/omarchy) and inspired by Ambxst. The integrated edge controller adapts arielhernandezmusa's Dock-style Bar Auto-hide. See the [Omarchy](licenses/omarchy.txt) and [auto-hide](licenses/auto-hide.txt) license notices. The supplied artwork belongs to its respective creators and is separate from those code licenses.
