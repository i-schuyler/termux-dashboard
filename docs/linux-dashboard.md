# Linux Dashboard Preview

The opt-in Linux profile is a prototype for Linux with Bash, Git, and tmux.

```sh
bash scripts/termux-dashboard --linux
bash scripts/termux-dashboard --linux --session work
bash scripts/termux-dashboard --linux --help
```

It uses the `linux-dashboard` tmux session by default. Use `--session NAME` before an optional window action to select another session. Names must start with a letter, digit, or underscore and may also contain hyphens. From outside tmux, launch attaches to that session or creates it. From inside tmux, it switches to that session or creates it first. With default tmux keys, press Ctrl-b then s to choose a session or Ctrl-b then d to detach. Reattach preserves the existing workspace.

The profile requires `~/projects`. Scripts come from `~/.local/bin`, with `~/bin` as the fallback. Pins and history for all Linux sessions are stored under `~/.config/linux-dashboard`.

## Windows

A fresh session creates these windows in order and opens on window 1, **New**.

| Window | Name | Behavior |
| --- | --- | --- |
| 1 | New | Press Enter to open another project picker. |
| 2 | Scripts | Lets you select an executable script. Press Enter to run the remembered script when one is available. If both scripts directories are unavailable, opens a shell in `~/projects` with instructions to create `~/.local/bin` and rerun the Scripts command. |
| 3 | Projects | Opens a shell in `~/projects`. |
| 4 | Current Project | Opens the main project picker. |

## Project flow

The project picker uses the familiar pinned, recent, and full-list prompts. Choose **New** to open another picker. Use **Current Project** to start the main project flow.

For a clean repository, the dashboard fetches and prunes only `origin` branch-tracking refs. Local tags, local branches, other remotes, and submodules are outside that refresh. The dashboard queries `origin` for its current default branch and checks that the advertised commit matches the fetched tracking ref.

Cleanup defaults to **No**. If the current branch is eligible for removal, cleanup first switches to the verified default branch. Before switching for cleanup or deleting a branch, the dashboard confirms that the listed branch still points to the same commit, still has the same missing upstream, and remains merged into the verified default. A separate fast-forward prompt appears only when the checked-out default branch is behind `origin` and also defaults to **No**. Before each approved switch, deletion, or fast-forward, the dashboard rechecks the worktree, current branch, and live default. If verification fails, further changes are skipped.

## Optional package check

The package check is offered only when a project has both `package.json` and `package-lock.json`, with no conflicting lockfiles. It runs `npm outdated --ignore-scripts`. Press Enter to skip. It does not install or upgrade packages and does not run package scripts.

When opted in, npm contacts the configured registry with dependency names. The report shows installed, wanted, and latest versions. Wanted versions satisfy the declared ranges. Latest is the version tagged `latest` in the configured registry. Review private package names before opting in. Test any package updates separately.

## Local data

Pins and history stay under the user’s Linux config directory. Edit `~/.config/linux-dashboard/pinned-projects.txt` and `~/.config/linux-dashboard/pinned-scripts.txt` to manage pins. The dashboard does not automatically upgrade packages.
