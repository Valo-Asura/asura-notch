# Asura Notch maintainer handover

**Status** — Beta 5. The project targets Omarchy with Hyprland and Quickshell. It depends on internal shell components. Verify the installed Omarchy version and available plugin commands before changing a live desktop.

## Start here

Read [setup and rollback](README.md#install-on-omarchy). Work in a clone on a separate branch. Use synthetic data for tests. The repository contains the bar plugin only. Users supply their own settings and assets.

| Area | Entry point | Watch for |
| --- | --- | --- |
| Plugin registration | [manifest.json](manifest.json) | The active entry point is under `plugins/asura.bar/shell/`. Older screenshots or checkout paths may predate it. |
| Bar and hover | [AsuraBar.qml](plugins/asura.bar/shell/AsuraBar.qml), [EdgeVisibility.qml](plugins/asura.bar/shell/EdgeVisibility.qml), [DashboardNotch.qml](plugins/asura.bar/shell/DashboardNotch.qml) | Top margin, exclusive zone, mouse hit area, auto-hide and wallpaper changes |
| Tabs and notifications | [Dashboard.qml](plugins/asura.bar/shell/Dashboard.qml), [IslandInbox.qml](plugins/asura.bar/shell/IslandInbox.qml) | Page order, unread state, DND and notification handling |
| Focus | [FocusStore.qml](plugins/asura.bar/shell/FocusStore.qml), [FocusLogic.js](plugins/asura.bar/shell/FocusLogic.js) | Atomic state writes, date validation, pause and restart behavior |

## Checks from the repository root

```bash
omarchy plugin validate .
/usr/bin/python3 -IB -m unittest discover -s tests
QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_Focus.qml
git diff --check
```

The Qt runner path above is for Arch. The Python calendar test uses a temporary loopback server and a fixture. It needs no real profile or private calendar.

## Manual acceptance

1. Back up shell settings and check the active plugin. Keep a terminal open for `omarchy plugin disable asura.bar`.
2. On a test desktop, pin the crown. Change the wallpaper and confirm the top edge stays aligned. Toggle auto-hide on occupied and empty workspaces.
3. Browse the carousel with the arrow keys, apply a test wallpaper and reopen it. Check the last successful folder.
4. Start a short Focus session. Pause, resume, close the notch, archive a sample task and undo. Test a reload and check that the countdown and tasks survive.
5. Check notification history and live inbox entries. Verify that Clear all dismisses notifications, DND is respected and Focus notices appear in the collapsed notch.

## Operational boundaries

- A user’s development clone and installed plugin may be at different commits. Check both before updating. A public push alone never updates the live shell.
- Review staged files, all outgoing commits, screenshots and metadata before publishing. Never commit a vault, task history, machine settings, notification text, real usage metrics, account information, private calendar URLs or server data.
- Keep screenshots, tasks and calendar examples demonstrative. Never commit a vault, task history, notification text or machine-specific state.
- For the next compatibility pass, prioritize a clean install, external Markdown edits and a multi-monitor wallpaper change. Record the shell version and reproducible steps for any regression.

## Prompt for the next maintainer

> Take over Asura Notch Beta 5. Read README.md and HANDOVER.md, inspect Git status and confirm which checkout is active. Start with the repository checks. Test pinned positioning after a wallpaper change and Focus persistence. Use only synthetic data and preserve existing user files. Report verified behavior, remaining risks and the smallest proposed fix. Get explicit authorization before deploying to the live desktop or publishing.
