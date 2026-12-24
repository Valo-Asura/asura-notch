# Asura Notch · Beta 5

A hover dashboard for the Omarchy top bar, with a Focus timer and an optional standalone study app.

[Install](#install-on-omarchy) · [Dashboard](#controls) · [Focus](#focus-and-to-do) · [Study setup](#asura-study) · [Rollback](#updates-and-rollback) · [Maintainer handover](HANDOVER.md)

> [!WARNING]
> **EXTREMELY IN BETA**
> This custom top bar depends on Omarchy shell internals. Back up your configuration before trying it. A shell update can break the layout, keyboard focus or notification handling.

Hover over the clock for playback, a calendar, notifications and quick controls. Left-click the crowned skull to pin or hide the bar. The stopwatch opens Focus and the book opens Asura Study.

**New in Beta 5** — The dashboard rail uses Phosphor Bold icons and smooth shoulders with rounded lower corners. The standalone study window reads Markdown decks, remembers the selected deck and advances after completion. The old control center and its two launch buttons have been removed. Brightness, volume and microphone controls remain available.

All screenshots use demonstration data. The example artwork, tasks, usage counters and weekly chart are illustrative.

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

The installer discovers one bar named `asura.bar`. The bundled workspace component styles the stock workspace slot. The stock power widget works as is. There is no need to copy widget directories or replace your shell configuration. The Study launcher has an optional setup below.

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
| Flame, palette, heartbeat and timer | Open the dashboard, wallpaper browser, system monitor and Focus timer. |
| Arrow keys, Home, End, Page Up and Page Down | Browse the carousel. You can also use the wheel, swipe, drag the cards or click a side preview. |
| Enter, Backspace and Escape | Open a folder or apply the preview, go up a folder, or return to the dashboard. |
| Trash button in Notifications | Dismiss live notifications and hide older items in this view. |
| Timer | Set a timer, select a task or review the archive. |
| Book | Open the standalone [Asura Study](#asura-study) widget after setup. |

The carousel opens at your current background on first use. Applying a wallpaper saves its path locally in `~/.local/state/omarchy/asura-notch.json`. Browsing or a failed change leaves the last successful selection intact. If the directory disappears, the picker falls back to the theme collection. The picker reads one directory at a time and supports PNG, JPEG, WebP, BMP and AVIF where Qt has a decoder.

The Dashboard includes notifications and history, Do Not Disturb, screen recording, reminders, caffeine, media playback, volume and microphone controls, a calendar, weather and quick controls.

## Focus and to-do

Hover over the clock and choose the **timer**. Click the timer face or its gear to set custom focus, break and long-break durations. Enter minutes or `MM:SS`. The defaults are 25, 5 and 15 minutes. Changing the current interval length resets it.

- Use reset, play/pause and skip below the ring. Start the next interval when ready. Four completed focus rounds earn a long break. Skipping a focus interval does not add a round.
- The collapsed notch shows the countdown in place of uptime. Finishing an interval shows a notice and respects Do Not Disturb.
- Type a task and press Enter or **+**. Optional due dates use `DD-MM-YYYY` and local time uses `HH:MM`. A time alone means today and a date alone means 23:59. Deadlines are labels in the list.
- Click the task name to focus on it. Check it off, edit with the pencil, or archive it. Use the broom to clear completed tasks. Undo is available for eight seconds after clearing or deleting.
- Tasks, timer settings and the running deadline stay local in `~/.local/state/omarchy/asura-focus/state.json`. This file contains task text. Keep it private.

![Focus timer and sample tasks](screenshots/focus.png)

<details>
<summary>Custom timer lengths</summary>

![Focus settings for work and two types of breaks](screenshots/focus-settings.png)

</details>

## Asura Study

The book opens a compact GTK 4 window that stays open when the notch closes. Choose a deck, select a question and flip the card. Mark it learned to record the date in Markdown and advance to the next unfinished card. Completing a numbered deck selects the next unfinished deck. The coding list and study timer are shared across decks.

![Study window with a sample deck, flashcard, coding problems and a simulated weekly chart](screenshots/study.png)

### Set up the optional app

Install GTK 4, Python 3 with PyGObject and Pycairo, and make sure `~/.local/bin` is on your session PATH. On Arch the relevant packages are `gtk4`, `python-gobject` and `python-cairo`. Obsidian is optional for editing Markdown. To use the Obsidian buttons, open the selected folder as a vault in Obsidian first.

Choose an existing vault directory or create a new one. For a plugin installation, run the commands below. For a development checkout, set `repo` to that checkout instead.

```bash
repo="$HOME/.config/omarchy/plugins/asura.bar"
vault="$HOME/Documents/Study"
mkdir -p "$vault"
bash "$repo/study/setup.sh" "$vault"
"$HOME/.local/bin/asura-study"
```

Setup creates a starter note only when missing. It records the vault directory in `~/.config/asura-study/vault` and links the launcher, menu entry and icon to the checkout. It stops if a launcher, entry or icon already exists. If you move the checkout, update those links. Back up your Markdown before testing.

| Inside the vault | What belongs there |
| --- | --- |
| `projects/asura-study.md` | Original topics, the DSA problem list and timed sessions. Keep the headings from the [starter file](study/examples/asura-study.md). |
| `projects/python-fullstack/01-web-basics.md` | An optional [example deck](study/examples/01-web-basics.md). Copy it here, then add more files named like `02-networks.md`. Reopen the widget to discover new decks. |

Keep one task per line under `## Topics`. Separate the title, question and answer using a middle dot with a space on each side.

```markdown
- [ ] Queue · Which item is served first? · The oldest item in a FIFO queue.
```

The DSA list accepts a title, problem number, difficulty and technique. **Open in Neovim** opens a Python file under `~/Work/asura-study-solutions`. **Start study** counts whole minutes until you stop or close the window. The seven-day chart uses reference goals of 180 minutes of study and 60 minutes of exercise. Focus has its own task list and countdown.

### Optional openGym calendar

If you already use [openGym](https://github.com/DuarteSantos8/openGym/blob/main/docs/MOBILE.md), enable finished workouts under **Settings → Integrations → Calendar feed**. Enter the private [calendar URL](https://github.com/DuarteSantos8/openGym/blob/main/docs/CALENDAR.md) directly into the widget. Install `libsecret` for `secret-tool` and use an unlocked desktop keyring. Use HTTPS for remote servers. HTTP is accepted on loopback.

The widget reads the feed every five minutes while open, keeps workout summaries in memory and stores the link in the keyring. **Disconnect** removes the stored link. The plugin does not install a server or open a network port.

## Wallpaper and system panels

![Compact wallpaper carousel with five overlapping previews](screenshots/wallpapers.png)

![System monitor and btop shortcut](screenshots/system.png)

## Optional extras

Install btop for the monitor shortcut and CLIamp for the music shortcut. Nerd Font symbols, Noto Sans Devanagari and Noto Sans CJK JP provide the icons and lettering. GPU and temperature readings depend on hardware support. The dashboard currently uses English labels.

## Inspiration and credits

- [Ambxst by Axenide](https://github.com/Axenide/Ambxst) inspired the expanding dashboard, its side tabs, the Phosphor Bold rail icons and the system monitor.
- [Phosphor Icons](https://phosphoricons.com/) provides the palette, heartbeat, timer and open-book rail icons under the MIT license. See the [license](licenses/phosphor.txt).
- [Omarchy](https://github.com/basecamp/omarchy) provides the shell, bar and widgets that Asura extends. See the [Omarchy license](licenses/omarchy.txt).
- The crowned skull integrates edge behavior adapted from [Dock-style Bar Auto-hide by arielhernandezmusa](https://github.com/arielhernandezmusa/omarchy-bar-autohide). See its [license](licenses/auto-hide.txt).
- The flame and study line icons were drawn for Asura from visual references. The notification panel backdrop graphic (`storm.png`) is original minimal vector artwork created for Asura Notch.

## License

Asura Notch is released under the MIT License. See [LICENSE](LICENSE). Third-party licenses are in [licenses/](licenses/).
