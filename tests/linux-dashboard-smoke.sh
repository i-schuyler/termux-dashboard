#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DASHBOARD="$ROOT/scripts/termux-dashboard"
TEMP_ROOT="$(mktemp -d)"
export HOME="$TEMP_ROOT/home" TMUX_TMPDIR="$TEMP_ROOT/tmux" TERMUX_DASHBOARD_NO_ATTACH=1
unset TMUX
mkdir -p "$HOME/projects/demo" "$HOME/.local/bin" "$HOME/bin" "$TMUX_TMPDIR"
cleanup() {
  tmux kill-server >/dev/null 2>&1 || true
  rm -rf "$TEMP_ROOT"
}
trap cleanup EXIT
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
wait_for() {
  local expected="$1"; shift
  local observed="" i
  for ((i=0; i<100; i++)); do
    observed="$("$@" 2>/dev/null || true)"
    [[ "$observed" == *"$expected"* ]] && return 0
    sleep 0.1
  done
  fail "expected '$expected', observed: $observed"
}
pane_text() { tmux capture-pane -pt "$1"; }
pane_cwd() { tmux display-message -pt "$1" '#{pane_current_path}'; }
selected() { tmux display-message -pt linux-dashboard '#{window_index}:#{window_name}'; }

# Isolate all commands that could otherwise contact a package registry or upgrade software.
mkdir -p "$TEMP_ROOT/stubs"
cat > "$TEMP_ROOT/stubs/npm" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$HOME/npm-calls"
STUB
cat > "$TEMP_ROOT/stubs/pkg" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$HOME/pkg-calls"
STUB
chmod +x "$TEMP_ROOT/stubs/npm" "$TEMP_ROOT/stubs/pkg"
export PATH="$TEMP_ROOT/stubs:$PATH"

help="$(bash "$DASHBOARD" --linux --help)"
[[ "$help" == *linux* ]] || fail 'Linux help missing'
bash "$DASHBOARD" --linux
wait_for '1:New' selected
windows="$(tmux list-windows -t linux-dashboard -F '#{window_index}:#{window_name}')"
[[ "$windows" == $'1:New\n2:Scripts\n3:Projects\n4:Current Project' ]] || fail "wrong windows: $windows"
wait_for 'Choose a project' pane_text 'linux-dashboard:4'
wait_for 'Choose a script' pane_text 'linux-dashboard:2'
wait_for "$HOME/projects" pane_cwd 'linux-dashboard:3'
wait_for "$HOME/.local/bin" pane_cwd 'linux-dashboard:2'
initial="$(pane_text 'linux-dashboard:4')"
[[ "$initial" != *'pkg update'* && "$initial" != *'Aliveness'* && "$initial" != *'Codex Alerts'* ]] || fail 'unexpected Termux prompt'

tmux select-window -t linux-dashboard:2
bash "$DASHBOARD" --linux
wait_for '2:Scripts' selected
[[ "$(tmux list-windows -t linux-dashboard -F '#{window_index}:#{window_name}')" == "$windows" ]] || fail 'reattach changed windows'
tmux send-keys -t linux-dashboard:1 C-m
wait_for 'Choose a project' pane_text 'linux-dashboard:5'
wait_for '5:Current Project' selected

# A named session shares Linux config while keeping its windows and focus separate.
mkdir -p "$HOME/.config/linux-dashboard"
printf 'demo\n' > "$HOME/.config/linux-dashboard/pinned-projects.txt"
bash "$DASHBOARD" --linux --session RN
wait_for 'Choose a project' pane_text 'RN:4'
[[ "$(pane_text 'RN:4')" == *demo* ]] || fail 'named session did not read shared pins'
[[ ! -e "$HOME/.config/RN" ]] || fail 'named session created a separate config'
tmux select-window -t RN:2
bash "$DASHBOARD" --linux --session RN
[[ "$(tmux display-message -pt RN '#{window_index}:#{window_name}')" == '2:Scripts' ]] || fail 'named reentry changed focus'
[[ "$(selected)" == '5:Current Project' ]] || fail 'named reentry changed default focus'
tmux send-keys -t RN:1 C-m
wait_for 'Choose a project' pane_text 'RN:5'
[[ "$(tmux list-windows -t linux-dashboard -F '#{window_index}:#{window_name}')" == *'5:Current Project'* ]] || fail 'default session changed'
[[ "$(tmux list-windows -t RN -F '#{window_index}:#{window_name}')" == *'5:Current Project'* ]] || fail 'New did not target named session'
for invalid in '' 'bad.name' 'bad:name' 'bad name' '--help'; do
  if bash "$DASHBOARD" --linux --session "$invalid" >/dev/null 2>&1; then
    fail "accepted invalid session name: $invalid"
  fi
done
if bash "$DASHBOARD" --linux --session >/dev/null 2>&1; then
  fail 'accepted missing session name'
fi

# Project flow: default-no npm check does not invoke npm; explicit yes does only outdated.
printf '{}\n' > "$HOME/projects/demo/package.json"
printf '{}\n' > "$HOME/projects/demo/package-lock.json"
mkdir -p "$HOME/.config/linux-dashboard"
printf 'demo\n' > "$HOME/.config/linux-dashboard/pinned-projects.txt"
printf '1\n\n' | bash "$DASHBOARD" --linux --current-project-window > "$TEMP_ROOT/default-output" 2>&1
[[ ! -e "$HOME/npm-calls" ]] || fail 'npm invoked on default-no'
printf '1\ny\n' | bash "$DASHBOARD" --linux --current-project-window > "$TEMP_ROOT/yes-output" 2>&1
[[ "$(cat "$HOME/npm-calls" 2>/dev/null)" == 'outdated --ignore-scripts' ]] || fail 'npm invocation differs from outdated --ignore-scripts'
[[ ! -e "$HOME/pkg-calls" ]] || fail 'pkg invoked on Linux'
# A competing lock prevents invoking npm even when a user elects a check.
rm -f "$HOME/npm-calls"
touch "$HOME/projects/demo/yarn.lock"
printf '1\n' | bash "$DASHBOARD" --linux --current-project-window > "$TEMP_ROOT/competing-output" 2>&1 || fail "competing lock flow: $(cat "$TEMP_ROOT/competing-output")"
[[ ! -e "$HOME/npm-calls" ]] || fail 'npm invoked with competing lock'
# The original picker hands its selected directory to the interactive pane.
tmux send-keys -t linux-dashboard:4 1 C-m
wait_for 'full list' pane_text 'linux-dashboard:4'
tmux send-keys -t linux-dashboard:4 1 C-m
wait_for "$HOME/projects/demo" pane_cwd 'linux-dashboard:4'
tmux send-keys -t linux-dashboard:5 1 C-m
wait_for 'full list' pane_text 'linux-dashboard:5'
tmux send-keys -t linux-dashboard:5 1 C-m
wait_for "$HOME/projects/demo" pane_cwd 'linux-dashboard:5'

# Local bare remote exercises cleanup and fast-forward without network access.
git -c init.defaultBranch=main init --bare "$TEMP_ROOT/remote.git" >/dev/null
git -c init.defaultBranch=main init "$TEMP_ROOT/seed" >/dev/null
git -C "$TEMP_ROOT/seed" config user.name Tester
git -C "$TEMP_ROOT/seed" config user.email test@example.invalid
printf 'initial\n' > "$TEMP_ROOT/seed/file"
git -C "$TEMP_ROOT/seed" add file
git -C "$TEMP_ROOT/seed" commit -m initial >/dev/null
git -C "$TEMP_ROOT/seed" remote add origin "$TEMP_ROOT/remote.git"
git -C "$TEMP_ROOT/seed" push -u origin main >/dev/null 2>&1
git --git-dir="$TEMP_ROOT/remote.git" symbolic-ref HEAD refs/heads/main
git clone "$TEMP_ROOT/remote.git" "$HOME/projects/repo" >/dev/null 2>&1
git -C "$HOME/projects/repo" config user.name Tester
git -C "$HOME/projects/repo" config user.email test@example.invalid
git -C "$HOME/projects/repo" checkout -b stale >/dev/null 2>&1
git -C "$HOME/projects/repo" push -u origin stale >/dev/null 2>&1
git -C "$HOME/projects/repo" checkout main >/dev/null 2>&1
git -C "$HOME/projects/repo" push origin --delete stale >/dev/null 2>&1
git -C "$HOME/projects/repo" tag local-only
git -C "$HOME/projects/repo" config fetch.pruneTags true
printf 'repo\n' > "$HOME/.config/linux-dashboard/pinned-projects.txt"
printf '1\n\n' | bash "$DASHBOARD" --linux --current-project-window > "$TEMP_ROOT/git-default" 2>&1
git -C "$HOME/projects/repo" show-ref --verify --quiet refs/heads/stale || fail 'default cleanup deleted branch'
git -C "$HOME/projects/repo" show-ref --verify --quiet refs/tags/local-only || fail 'fetch pruned local-only tag'
printf 'dirty\n' >> "$HOME/projects/repo/file"
printf '1\n' | bash "$DASHBOARD" --linux --current-project-window > "$TEMP_ROOT/git-dirty" 2>&1
git -C "$HOME/projects/repo" show-ref --verify --quiet refs/heads/stale || fail 'dirty cleanup deleted branch'
git -C "$HOME/projects/repo" checkout -- file
# Change the selected current branch's upstream while approval is pending.
git -C "$HOME/projects/repo" checkout stale >/dev/null 2>&1
printf -v dashboard_command 'bash %q --linux --current-project-window' "$DASHBOARD"
tmux new-window -t linux-dashboard: -n approval-test "$dashboard_command"
wait_for 'Project selection' pane_text 'linux-dashboard:approval-test'
tmux send-keys -t linux-dashboard:approval-test 1 C-m
wait_for 'Delete listed stale branches?' pane_text 'linux-dashboard:approval-test'
git -C "$HOME/projects/repo" branch --set-upstream-to=origin/main stale >/dev/null
tmux send-keys -t linux-dashboard:approval-test y C-m
wait_for 'cleanup stopped' pane_text 'linux-dashboard:approval-test'
git -C "$HOME/projects/repo" show-ref --verify --quiet refs/heads/stale || fail 'cleanup deleted branch with restored upstream'
[[ "$(git -C "$HOME/projects/repo" branch --show-current)" == stale ]] || fail 'cleanup switched away from branch with restored upstream'
tmux kill-window -t linux-dashboard:approval-test
git -C "$HOME/projects/repo" config branch.stale.merge refs/heads/stale
git -C "$HOME/projects/repo" checkout main >/dev/null 2>&1
printf '1\ny\n' | bash "$DASHBOARD" --linux --current-project-window > "$TEMP_ROOT/git-clean" 2>&1
if git -C "$HOME/projects/repo" show-ref --verify --quiet refs/heads/stale; then fail 'approved cleanup did not delete branch'; fi
printf 'remote\n' >> "$TEMP_ROOT/seed/file"
git -C "$TEMP_ROOT/seed" add file
git -C "$TEMP_ROOT/seed" commit -m remote >/dev/null
git -C "$TEMP_ROOT/seed" push >/dev/null 2>&1
before="$(git -C "$HOME/projects/repo" rev-parse HEAD)"
printf '1\n\n' | bash "$DASHBOARD" --linux --current-project-window > "$TEMP_ROOT/git-behind" 2>&1
[[ "$(git -C "$HOME/projects/repo" rev-parse HEAD)" == "$before" ]] || fail 'default fast-forward changed HEAD'
printf '1\ny\n' | bash "$DASHBOARD" --linux --current-project-window > "$TEMP_ROOT/git-ff" 2>&1
[[ "$(git -C "$HOME/projects/repo" rev-parse HEAD)" == "$(git -C "$TEMP_ROOT/seed" rev-parse HEAD)" ]] || fail 'approved fast-forward failed'
# Remote HEAD changes while the cached origin/HEAD still points at main.
printf 'another main commit\n' >> "$TEMP_ROOT/seed/file"
git -C "$TEMP_ROOT/seed" add file
git -C "$TEMP_ROOT/seed" commit -m 'advance main' >/dev/null
git -C "$TEMP_ROOT/seed" push >/dev/null 2>&1
git -C "$TEMP_ROOT/seed" checkout -b trunk >/dev/null 2>&1
git -C "$TEMP_ROOT/seed" push origin trunk >/dev/null 2>&1
git --git-dir="$TEMP_ROOT/remote.git" symbolic-ref HEAD refs/heads/trunk
[[ "$(git -C "$HOME/projects/repo" symbolic-ref refs/remotes/origin/HEAD)" == refs/remotes/origin/main ]] || fail 'fixture must retain cached origin/HEAD main'
before="$(git -C "$HOME/projects/repo" rev-parse HEAD)"
printf '1\ny\n' | bash "$DASHBOARD" --linux --current-project-window > "$TEMP_ROOT/git-changed-default" 2>&1
[[ "$(git -C "$HOME/projects/repo" rev-parse HEAD)" == "$before" ]] || fail 'fast-forwarded old default branch after remote HEAD changed'
[[ "$(cat "$TEMP_ROOT/git-changed-default")" == *"default 'trunk'"* ]] || fail 'current remote default trunk was not reported'

# A fresh home with no scripts directories still opens the complete workspace.
tmux kill-server >/dev/null 2>&1
export HOME="$TEMP_ROOT/fresh-home" TMUX_TMPDIR="$TEMP_ROOT/fresh-tmux"
mkdir -p "$HOME/projects" "$TMUX_TMPDIR"
bash "$DASHBOARD" --linux
wait_for '1:New' selected
windows="$(tmux list-windows -t linux-dashboard -F '#{window_index}:#{window_name}')"
[[ "$windows" == $'1:New\n2:Scripts\n3:Projects\n4:Current Project' ]] || fail "missing-scripts windows: $windows"
wait_for "$HOME/projects" pane_cwd 'linux-dashboard:2'
wait_for 'Create ~/.local/bin' pane_text 'linux-dashboard:2'
[[ ! -e "$HOME/.local/bin" && ! -e "$HOME/bin" ]] || fail 'scripts directories created implicitly'
printf 'PASS: Linux dashboard smoke\n'
