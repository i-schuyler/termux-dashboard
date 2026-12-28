# Linux Dashboard Preview

The opt-in Linux profile is a prototype for Linux with Bash, Git, and tmux.

```sh
bash scripts/termux-dashboard --linux
bash scripts/termux-dashboard --linux --help
```

It uses the separate `linux-dashboard` tmux session. From outside tmux, launch attaches to that session or creates it. From inside tmux, it switches to that session or creates it first. With default tmux keys, press Ctrl-b then s to choose a session or Ctrl-b then d to detach. Reattach preserves the existing workspace.

The profile requires `~/projects`. Scripts come from `~/.local/bin`, with `~/bin` as the fallback. Pins and history are stored under `~/.config/linux-dashboard`.

## Windows

A fresh session creates these windows in order and opens on window 1, **New**.

| Window | Name | Behavior |
| --- | --- | --- |
| 1 | New | Press Enter to open another project picker. |
| 2 | Scripts | Lets you select an executable script. Press Enter to run the remembered script when one is available. |
| 3 | Projects | Opens a shell in `~/projects`. |
| 4 | Current Project | Opens the main project picker. |

## Project flow

The project picker uses the familiar pinned, recent, and full-list prompts. Choose **New** to open another picker. Use **Current Project** to start the main project flow.

For a clean repository, the dashboard runs `git fetch --prune origin` before checking eligible stale branches. Cleanup is optional and defaults to **No**. Switching branches and removing an eligible branch require an explicit **Yes**. If the current branch is eligible, the dashboard switches to the detected default branch before removing it. A separate prompt appears only when that default branch is behind its remote. It also defaults to **No** and fast-forwards only after an explicit **Yes**. The dashboard does not create merge commits or rebase local work.

## Optional package check

The package check is offered only when a project has both `package.json` and `package-lock.json`, with no conflicting lockfiles. It runs `npm outdated --ignore-scripts`. Press Enter to skip. It does not install or upgrade packages and does not run package scripts.

When opted in, npm contacts the configured registry with dependency names. The report shows installed, wanted, and latest versions. Wanted versions satisfy the declared ranges. Latest is the version tagged `latest` in the configured registry. Review private package names before opting in. Test any package updates separately.

## Local data

Pins and history stay under the user’s Linux config directory. Edit `~/.config/linux-dashboard/pinned-projects.txt` and `~/.config/linux-dashboard/pinned-scripts.txt` to manage pins. The dashboard does not automatically upgrade packages.
