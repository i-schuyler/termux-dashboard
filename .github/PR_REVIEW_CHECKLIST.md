# Dashboard PR review checklist

Complete each check in a full review. Record the evidence or a reason the check does not apply.

- [ ] `TD-TERMUX` Verify the default shortcut follows the [Termux window order and startup focus](../docs/termux-dashboard.md) with Aliveness enabled and disabled. Reattach preserves the active window.
- [ ] `TD-LINUX` Verify the [Linux profile](../docs/linux-dashboard.md) uses its own session and state. A fresh session opens on `1 New`, followed by `2 Scripts`, `3 Projects`, and `4 Current Project`, regardless of the tmux base index. Reattach preserves focus, an in-tmux launch switches clients to the dashboard session, and `TERMUX_DASHBOARD_NO_ATTACH=1` skips attachment.
- [ ] `TD-PANES` Check actual pane paths and output for project and script selections, Enter defaults, Exit, and recoverable failures. Verify pinned, recent, and full-list menus, the Projects shell, and the repeatable New launcher.
- [ ] `TD-GIT` Verify dirty trees skip cleanup and updates, stale cleanup protects the default branch and uses non-force deletion, and updates are offered only on the clean default branch when it is behind. On Linux, verify fetching `origin` precedes status and cleanup, fetch failure blocks changes, cleanup and fast-forward require separate opt-ins, and fast-forward uses `--ff-only`.
- [ ] `TD-PACKAGES` Keep the Termux package prompt opt-in. On Linux, verify package checks require npm and the matching npm manifest and lockfile, skip conflicting lockfiles, disclose registry contact, and run `npm outdated --ignore-scripts` only on explicit approval.
- [ ] `TD-BOUNDARIES` Preserve `scripts/termux-dashboard` as the single-file Termux shortcut with its Termux shebang. Keep installation and widget integration in `termux-shortcuts` and the Codex alert runtime in `crosshost-utils`.
- [ ] `TD-TESTS` Verify shell lint with ShellCheck and both dashboard smoke suites in CI. Use isolated tmux sessions, fixture Git repositories, and stub package and alert commands for behavior checks.
