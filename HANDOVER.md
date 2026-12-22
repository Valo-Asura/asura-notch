# Asura Notch maintainer handover

**Status** — Beta 5. The project targets Omarchy with Hyprland and Quickshell. It depends on internal shell components. Verify the installed Omarchy version and available plugin commands before changing a live desktop.

## Start here

Read [setup and rollback](README.md#install-on-omarchy). Work in a clone on a separate branch. Use a disposable vault and synthetic data for tests. The repository contains the bar, optional study client, notification helper and examples. Users supply their own notes, services and credentials.

| Area | Entry point | Watch for |
| --- | --- | --- |
| Plugin registration | [manifest.json](manifest.json) | The active entry point is under `plugins/asura.bar/shell/`. Older screenshots or checkout paths may predate it. |
| Bar and hover | [AsuraBar.qml](plugins/asura.bar/shell/AsuraBar.qml), [EdgeVisibility.qml](plugins/asura.bar/shell/EdgeVisibility.qml), [DashboardNotch.qml](plugins/asura.bar/shell/DashboardNotch.qml) | Top margin, exclusive zone, mouse hit area, auto-hide and wallpaper changes |
| Tabs and alerts | [Dashboard.qml](plugins/asura.bar/shell/Dashboard.qml), [AssistantFeed.qml](plugins/asura.bar/shell/AssistantFeed.qml), [telemetry.py](plugins/asura.bar/shell/telemetry.py) | Page order, unread state, missing summaries and stale readings |
| Focus | [FocusStore.qml](plugins/asura.bar/shell/FocusStore.qml), [FocusLogic.js](plugins/asura.bar/shell/FocusLogic.js) | Atomic state writes, date validation, pause and restart behavior |
| Study | [app.py](study/app.py), [model.py](study/model.py), [gym.py](study/gym.py) | Preserve edits made outside the widget. Shared DSA and sessions belong to the base note. The calendar URL belongs in the keyring. |
| Installation | [setup.sh](study/setup.sh), [examples](study/examples/) | Test with a path containing spaces. Keep existing vault files intact. |

## Checks from the repository root

```bash
omarchy plugin validate .
/usr/bin/python3 -IB -m unittest discover -s tests
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_Focus.qml
desktop-file-validate study/io.asura.Study.desktop
bash -n study/setup.sh
git diff --check
```

The Qt runner path above is for Arch. The Python calendar test uses a temporary loopback server and a fixture. It needs no real profile or private calendar.

## Manual acceptance

1. Back up shell settings and check the active plugin. Keep a terminal open for `omarchy plugin disable asura.bar`.
2. On a test desktop, pin the crown. Change the wallpaper and confirm the top edge stays aligned. Toggle auto-hide on occupied and empty workspaces.
3. Browse the carousel with the arrow keys, apply a test wallpaper and reopen it. Check the last successful folder.
4. Start a short Focus session. Pause, resume, close the notch, archive a sample task and undo. Test a reload and check that the countdown and tasks survive.
5. Check the butterfly with missing and populated demo summaries. Verify that the unread marker clears on entry. Check system notifications separately.
6. Run Study setup against a disposable folder. Add two numbered sample decks and complete one. Verify that the next deck opens, the shared coding list stays intact and external edits are reflected. Try the optional calendar only with an approved test feed.

## Operational boundaries

- The bar and Study client have independent lifecycles. Study starts from a symlink in the user’s application path. Removing the bar checkout can leave broken links.
- To uninstall Study, remove only the links created by setup after checking their targets. These are `~/.local/bin/asura-study`, `~/.local/share/applications/io.asura.Study.desktop` and `~/.local/share/icons/hicolor/scalable/apps/io.asura.Study.svg`. Retain the vault and preference files. Use Disconnect before removal to forget an optional calendar link.
- A user’s development clone and installed plugin may be at different commits. Check both before updating. A public push alone never updates the live shell.
- Review staged files, all outgoing commits, screenshots and metadata before publishing. Never commit a vault, task history, machine settings, notification text, real usage metrics, account information, private calendar URLs or server data.
- Missing telemetry is expected without local provider summaries. Billing, cache and latency require a separate gateway. Keep sample readings clearly labeled.
- For the next compatibility pass, prioritize a clean install, external Markdown edits and a multi-monitor wallpaper change. Record the shell version and reproducible steps for any regression.

## Prompt for the next maintainer

> Take over Asura Notch Beta 5. Read README.md and HANDOVER.md, inspect Git status and confirm which checkout is active. Start with the repository checks and a disposable Study vault. Test pinned positioning after a wallpaper change, Focus persistence and automatic deck advancement. Use only synthetic data and preserve existing user files. Report verified behavior, remaining risks and the smallest proposed fix. Get explicit authorization before deploying to the live desktop or publishing.
