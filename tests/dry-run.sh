#!/usr/bin/env bash
# Exercises install.sh on any Linux box with stubbed system tools, so no package is really installed.
#   bash tests/dry-run.sh
# Stub bodies are single-quoted on purpose; pass/fail always return 0, so A && B || C is safe here.
# shellcheck disable=SC2016,SC2015
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
fails=0

pass() { printf 'PASS %s\n' "$1"; }
fail() { printf 'FAIL %s\n' "$1"; fails=$((fails + 1)); }
expect() { # expect NAME PATTERN FILE
  if grep -qF -- "$2" "$3"; then pass "$1"; else fail "$1 (missing: $2)"; fi
}
reject() { # reject NAME PATTERN FILE
  if grep -qF -- "$2" "$3"; then fail "$1 (unexpected: $2)"; else pass "$1"; fi
}

# stub DIR NAME BODY: create an executable stub command.
stub() { printf '#!/usr/bin/env bash\n%s\n' "$3" >"$1/$2"; chmod +x "$1/$2"; }

# Runs install.sh with only the stubs and core utilities on PATH, piped through stdin like curl | bash.
run_script() { # run_script BIN HOME OUT [ENV...]
  local bin="$1" home="$2" out="$3"; shift 3
  local rc=0
  env -i HOME="$home" PATH="$bin:/usr/bin:/bin" ALLOW_ROOT=1 TERM=dumb "$@" \
    bash -s >"$out" 2>&1 <"$ROOT/install.sh" || rc=$?
  echo "$rc"
}

# Hide real tools that could change this machine or leak in.
hide_real() {
  local bin="$1" t
  for t in pacman yay gh gpg sudo makepkg claude npm npx rustup git curl; do
    stub "$bin" "$t" 'echo "unexpected real call: $(basename "$0") $*" >&2; exit 99'
  done
}

# ---- 1. Fresh machine, dry run: every step announced, nothing executed.
B1="$WORK/bin1" H1="$WORK/home1"; mkdir -p "$B1" "$H1/.local/share/omarchy"
hide_real "$B1"
stub "$B1" pacman 'exit 1'            # nothing installed
stub "$B1" gh 'exit 1'                # not signed in
stub "$B1" gpg 'exit 1'
rm "$B1/yay" "$B1/claude"             # yay and Claude Code missing: both must be installed
rc="$(run_script "$B1" "$H1" "$WORK/out1" DRY_RUN=1)"
[[ "$rc" == 0 ]] && pass "dry run exits 0" || { fail "dry run exits 0 (got $rc)"; cat "$WORK/out1"; }
expect "announces yay bootstrap" "yay-bin.git" "$WORK/out1"
expect "installs repo apps" "pacman -S --needed --noconfirm git github-cli firefox obsidian mpv python python-pipx fuse2 gnome-keyring libsecret" "$WORK/out1"
expect "imports dropbox key" "--recv-keys 1C61A2656FB57B7E4DE0F4C1FC918B335044912E" "$WORK/out1"
expect "installs AUR apps" "github-desktop-bin spotatui-bin dropbox claude-desktop" "$WORK/out1"
expect "installs Claude Code" "claude.ai/install.sh" "$WORK/out1"
expect "claude-desktop keyring flag" "--password-store=gnome-libsecret" "$WORK/out1"
expect "GitHub sign-in" "[dry-run] gh auth login" "$WORK/out1"
expect "Strata installer" "packaging/arch/install.sh" "$WORK/out1"
expect "Soros build" "npx tauri build --bundles appimage" "$WORK/out1"
expect "autostart line" "exec-once = uwsm-app -- $H1/.local/bin/soros" "$WORK/out1"
expect "manual steps" "Finish by hand" "$WORK/out1"
reject "no real calls" "unexpected real call" "$WORK/out1"
[[ ! -e "$H1/.config/hypr/autostart.conf" ]] && pass "dry run writes nothing" || fail "dry run wrote autostart.conf"

# ---- 2. Everything already set up: a re-run skips each step and leaves autostart alone.
B2="$WORK/bin2" H2="$WORK/home2"; mkdir -p "$B2" "$H2/.local/share/omarchy" "$H2/.config/hypr" "$H2/.local/bin"
hide_real "$B2"
stub "$B2" pacman 'exit 0'            # everything installed
stub "$B2" yay 'exit 0'
stub "$B2" claude 'exit 0'
stub "$B2" sudo 'exit 0'
stub "$B2" gpg 'exit 0'
stub "$B2" gh 'case "$1 $2" in "auth status") exit 0;; "release view") exit 1;; esac; echo "gh $*"; exit 1'
stub "$B2" git 'echo "git $*"; exit 0'
printf '#!/bin/sh\n' >"$H2/.local/bin/soros"; chmod +x "$H2/.local/bin/soros"
printf 'exec-once = uwsm-app -- %s/.local/bin/soros\n' "$H2" >"$H2/.config/hypr/autostart.conf"
cp "$H2/.config/hypr/autostart.conf" "$WORK/autostart.before"
# Soros has no release here, so it rebuilds from source: let the stubs make that succeed.
mkdir -p "$H2/.local/src/soros/.git" "$H2/.local/src/soros/ui/src-tauri/target/release/bundle/appimage"
touch "$H2/.local/src/soros/ui/src-tauri/target/release/bundle/appimage/Soros_0.1.0_amd64.AppImage"
stub "$B2" npm 'exit 0'
stub "$B2" npx 'exit 0'
stub "$B2" rustup 'exit 0'
rc="$(run_script "$B2" "$H2" "$WORK/out2")"
[[ "$rc" == 0 ]] && pass "re-run exits 0" || { fail "re-run exits 0 (got $rc)"; cat "$WORK/out2"; }
expect "skips yay" "yay already installed" "$WORK/out2"
expect "skips repo apps" "All present: git" "$WORK/out2"
expect "skips Claude" "Claude Code already installed" "$WORK/out2"
expect "skips sign-in" "Already signed in to GitHub" "$WORK/out2"
expect "skips Strata without release" "Strata has no release yet" "$WORK/out2"
expect "skips autostart" "Soros already starts at login" "$WORK/out2"
cmp -s "$WORK/autostart.before" "$H2/.config/hypr/autostart.conf" && pass "autostart not duplicated" \
  || fail "autostart.conf changed on re-run"
reject "no real calls (re-run)" "unexpected real call" "$WORK/out2"

# ---- 3. A failing step is reported, the rest still run, and the exit code is non-zero.
B3="$WORK/bin3" H3="$WORK/home3"; mkdir -p "$B3" "$H3/.local/share/omarchy"
hide_real "$B3"
stub "$B3" sudo '[[ "$1" == -v ]] && exit 0; "$@"'
stub "$B3" pacman '[[ "$1" == -Q ]] && exit 1; echo "pacman: download failed" >&2; exit 1'
stub "$B3" yay 'exit 0'
stub "$B3" claude 'exit 0'
stub "$B3" gpg 'exit 0'
stub "$B3" gh 'case "$1 $2" in "auth status") exit 0;; "release view") exit 1;; esac; exit 1'
rc="$(run_script "$B3" "$H3" "$WORK/out3")"
[[ "$rc" != 0 ]] && pass "failure gives non-zero exit" || fail "failure gives non-zero exit"
expect "failure listed" "✗ Apps from Arch repos" "$WORK/out3"
expect "later steps still run" "Start Soros at login" "$WORK/out3"
grep -qF "/.local/bin/soros" "$H3/.config/hypr/autostart.conf" 2>/dev/null && pass "autostart written for real" \
  || fail "autostart written for real"

echo
if [[ "$fails" -gt 0 ]]; then echo "$fails check(s) failed"; exit 1; fi
echo "All checks passed"
