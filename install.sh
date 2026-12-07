#!/usr/bin/env bash
# Oliver's Omarchy setup. Run on a fresh Omarchy (Arch + Hyprland) install:
#
#   curl -fsSL https://raw.githubusercontent.com/OliverCastleton/omarchy-setup/main/install.sh | bash
#
# Safe to re-run: every step checks whether it's already done and skips it.
# DRY_RUN=1 prints what would run without changing anything.
# Holds no secrets. Sign-ins (GitHub, Dropbox, Spotify, Claude, Soros) are done interactively.
set -euo pipefail

DRY_RUN="${DRY_RUN:-0}"
SRC_DIR="${SRC_DIR:-$HOME/.local/src}"
BIN_DIR="$HOME/.local/bin"
APPS_DIR="$HOME/.local/share/applications"
HYPR_AUTOSTART="$HOME/.config/hypr/autostart.conf"
SOROS_REPO="OliverCastleton/Soros"
STRATA_REPO="OliverCastleton/strata"

# Official repo packages (pacman) and AUR packages (yay).
# fuse2: AppImages (Soros) need libfuse2 to run.
PACMAN_PKGS=(git github-cli firefox obsidian mpv python python-pipx fuse2 gnome-keyring libsecret)
# claude-desktop repackages Anthropic's official .deb for Arch (Chat, Cowork, Claude Code in the app).
AUR_PKGS=(github-desktop-bin spotatui-bin dropbox claude-desktop)
# Dropbox's AUR package verifies its download with this key (see the AUR PKGBUILD's validpgpkeys).
DROPBOX_KEY="1C61A2656FB57B7E4DE0F4C1FC918B335044912E"
# Build deps for the Soros Tauri app (Arch names for the CI's apt list).
SOROS_BUILD_PKGS=(base-devel webkit2gtk-4.1 libayatana-appindicator librsvg xdotool openssl nodejs npm rustup)

DONE=() SKIPPED=() FAILED=()

if [[ -t 1 ]]; then
  B=$'\e[1m' G=$'\e[32m' Y=$'\e[33m' R=$'\e[31m' C=$'\e[36m' N=$'\e[0m'
else
  B="" G="" Y="" R="" C="" N=""
fi

step() { printf '\n%s==> %s%s\n' "$B$C" "$1" "$N"; }
info() { printf '    %s\n' "$1"; }
warn() { printf '    %s%s%s\n' "$Y" "$1" "$N"; }

# run CMD...: execute, or just print it in dry-run mode.
run() {
  if [[ "$DRY_RUN" == 1 ]]; then
    printf '    [dry-run] %s\n' "$*"
  else
    "$@"
  fi
}

# task NAME FUNCTION: run one step; a failure is recorded and the rest carry on.
task() {
  local name="$1" fn="$2" rc=0
  step "$name"
  # Not "( ... ) || rc=$?": bash ignores set -e inside a subshell that is part of an || list.
  set +e
  ( set -e; "$fn" )
  rc=$?
  set -e
  case "$rc" in
    0) DONE+=("$name") ;;
    3) SKIPPED+=("$name") ;;
    *) FAILED+=("$name"); printf '    %sFailed (exit %s), continuing.%s\n' "$R" "$rc" "$N" ;;
  esac
}

have() { command -v "$1" >/dev/null 2>&1; }
installed() { pacman -Q "$1" >/dev/null 2>&1; }

# ---------------------------------------------------------------- checks

preflight() {
  if [[ "$EUID" -eq 0 && "${ALLOW_ROOT:-0}" != 1 ]]; then
    echo "Run this as your normal user, not root. It uses sudo when it needs to." >&2
    exit 1
  fi
  if ! have pacman; then
    if [[ "$DRY_RUN" == 1 ]]; then
      warn "No pacman found (dry run, continuing anyway)."
    else
      echo "This script is for Arch/Omarchy (pacman not found)." >&2
      exit 1
    fi
  fi
  if [[ ! -d "$HOME/.local/share/omarchy" ]]; then
    warn "Omarchy not detected (~/.local/share/omarchy missing). Continuing, but this is built for Omarchy."
  fi
  if ! have yay; then
    warn "yay not found. Omarchy ships it; AUR packages will be installed after bootstrapping it."
  fi
  if [[ "$DRY_RUN" != 1 ]]; then
    sudo -v   # ask for the sudo password once, up front
  fi
}

# ---------------------------------------------------------------- packages

install_yay() {
  if have yay; then info "yay already installed."; return 3; fi
  run sudo pacman -S --needed --noconfirm base-devel git
  local dir
  dir="$(mktemp -d)"
  run git clone https://aur.archlinux.org/yay-bin.git "$dir/yay-bin"
  if [[ "$DRY_RUN" == 1 ]]; then
    printf '    [dry-run] (cd %s && makepkg -si --noconfirm)\n' "$dir/yay-bin"
  else
    (cd "$dir/yay-bin" && makepkg -si --noconfirm)
  fi
}

install_pacman_pkgs() {
  local missing=() p
  for p in "${PACMAN_PKGS[@]}"; do installed "$p" || missing+=("$p"); done
  if [[ ${#missing[@]} -eq 0 ]]; then info "All present: ${PACMAN_PKGS[*]}"; return 3; fi
  info "Installing: ${missing[*]}"
  run sudo pacman -S --needed --noconfirm "${missing[@]}"
}

install_aur_pkgs() {
  local missing=() p
  for p in "${AUR_PKGS[@]}"; do installed "$p" || missing+=("$p"); done
  if [[ ${#missing[@]} -eq 0 ]]; then info "All present: ${AUR_PKGS[*]}"; return 3; fi
  if [[ " ${missing[*]} " == *" dropbox "* ]] && ! gpg --list-keys "$DROPBOX_KEY" >/dev/null 2>&1; then
    info "Importing Dropbox's signing key."
    run gpg --keyserver hkps://keyserver.ubuntu.com --recv-keys "$DROPBOX_KEY"
  fi
  info "Installing from AUR: ${missing[*]}"
  run yay -S --needed --noconfirm --answerdiff None --answerclean None "${missing[@]}"
}

install_claude_code() {
  if have claude || [[ -x "$HOME/.local/bin/claude" ]]; then info "Claude Code already installed."; return 3; fi
  # Official native installer (https://docs.claude.com/en/docs/claude-code/setup).
  if [[ "$DRY_RUN" == 1 ]]; then
    info "[dry-run] curl -fsSL https://claude.ai/install.sh | bash"
  else
    curl -fsSL https://claude.ai/install.sh | bash
  fi
}

# Electron doesn't see Hyprland as a known desktop, so without this flag it can't save the login in the keyring.
claude_desktop_setup() {
  local flags="$HOME/.config/claude-desktop-flags.conf" line="--password-store=gnome-libsecret"
  # Cowork runs a local VM and needs hardware virtualization.
  if [[ "$DRY_RUN" != 1 && ! -e /dev/kvm ]]; then
    warn "/dev/kvm is missing: Cowork won't work until you enable Intel VT-x / AMD-V (SVM) in the BIOS."
  fi
  if [[ -f "$flags" ]] && grep -qxF "$line" "$flags"; then
    info "Claude Desktop keyring flag already set."
    return 3
  fi
  run mkdir -p "$HOME/.config"
  if [[ "$DRY_RUN" == 1 ]]; then info "[dry-run] append '$line' to $flags"; else printf '%s\n' "$line" >>"$flags"; fi
}

# ---------------------------------------------------------------- GitHub sign-in

github_login() {
  if gh auth status >/dev/null 2>&1; then info "Already signed in to GitHub."; return 3; fi
  if [[ "$DRY_RUN" == 1 ]]; then info "[dry-run] gh auth login"; return 0; fi
  if [[ ! -r /dev/tty ]]; then warn "No terminal to sign in from. Run 'gh auth login' yourself, then re-run."; return 1; fi
  info "Sign in to GitHub (needed for the private Soros repo). Pick 'Login with a web browser'."
  gh auth login --git-protocol https --web </dev/tty
  gh auth setup-git
}

# clone_or_update REPO DIR: shallow clone, or fast-forward an existing clone.
clone_or_update() {
  local repo="$1" dir="$2"
  if [[ -d "$dir/.git" ]]; then
    info "Updating $dir"
    run git -C "$dir" pull --ff-only
  else
    run mkdir -p "$(dirname "$dir")"
    run gh repo clone "$repo" "$dir" -- --depth 1
  fi
}

has_release() { gh release view --repo "$1" >/dev/null 2>&1; }

# ---------------------------------------------------------------- Strata

install_strata() {
  if installed strata; then
    info "Strata is installed. Re-running its installer to pick up a newer release."
  fi
  if [[ "$DRY_RUN" != 1 ]] && ! has_release "$STRATA_REPO"; then
    warn "Strata has no release yet, skipping. Re-run this script once it has one."
    return 3
  fi
  clone_or_update "$STRATA_REPO" "$SRC_DIR/strata"
  run bash "$SRC_DIR/strata/packaging/arch/install.sh"
}

# ---------------------------------------------------------------- Soros

write_soros_desktop_entry() {
  run mkdir -p "$APPS_DIR"
  if [[ "$DRY_RUN" == 1 ]]; then info "[dry-run] write $APPS_DIR/soros.desktop"; return; fi
  cat >"$APPS_DIR/soros.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Soros
Comment=Oliver's Soros apps (Time watcher lives in the tray)
Exec=$BIN_DIR/soros
Icon=soros
Categories=Productivity;
Terminal=false
EOF
}

install_soros_from_release() {
  local tmp
  tmp="$(mktemp -d)"
  info "Downloading the latest Soros AppImage."
  run gh release download --repo "$SOROS_REPO" --pattern '*.AppImage' --dir "$tmp"
  if [[ "$DRY_RUN" == 1 ]]; then
    info "[dry-run] install the AppImage to $BIN_DIR/soros"
    return
  fi
  local app
  app="$(find "$tmp" -name '*.AppImage' | head -n1)"
  [[ -n "$app" ]] || { warn "The release has no AppImage."; return 1; }
  install -Dm755 "$app" "$BIN_DIR/soros"
}

install_soros_from_source() {
  warn "Soros has no release yet, so it will be built from source (takes several minutes)."
  local missing=() p
  for p in "${SOROS_BUILD_PKGS[@]}"; do installed "$p" || missing+=("$p"); done
  # rustup conflicts with the plain rust package; skip it if rust is already there.
  if installed rust; then
    local keep=()
    for p in "${missing[@]}"; do [[ "$p" == rustup ]] || keep+=("$p"); done
    missing=("${keep[@]}")
  fi
  if [[ ${#missing[@]} -gt 0 ]]; then
    info "Installing build tools: ${missing[*]}"
    run sudo pacman -S --needed --noconfirm "${missing[@]}"
  fi
  if installed rustup && ! rustup default >/dev/null 2>&1; then
    run rustup default stable
  fi
  clone_or_update "$SOROS_REPO" "$SRC_DIR/soros"
  local ui="$SRC_DIR/soros/ui"
  if [[ "$DRY_RUN" == 1 ]]; then
    info "[dry-run] (cd $ui && npm ci && NO_STRIP=true npx tauri build --bundles appimage)"
    info "[dry-run] install the AppImage to $BIN_DIR/soros"
    return
  fi
  # NO_STRIP: linuxdeploy's bundled strip can't handle Arch's newer binaries.
  (cd "$ui" && npm ci && NO_STRIP=true npx tauri build --bundles appimage)
  local app
  app="$(find "$ui/src-tauri/target/release/bundle/appimage" -name '*.AppImage' | head -n1)"
  [[ -n "$app" ]] || { warn "Build finished but no AppImage was found."; return 1; }
  install -Dm755 "$app" "$BIN_DIR/soros"
}

install_soros() {
  if ! gh auth status >/dev/null 2>&1 && [[ "$DRY_RUN" != 1 ]]; then
    warn "Not signed in to GitHub, so the private Soros repo can't be reached."
    return 1
  fi
  if [[ -x "$BIN_DIR/soros" ]]; then
    info "Soros is installed. Updating it."
  fi
  if [[ "$DRY_RUN" != 1 ]] && has_release "$SOROS_REPO"; then
    install_soros_from_release
  elif [[ "$DRY_RUN" == 1 ]]; then
    info "[dry-run] gh release view --repo $SOROS_REPO (release if found, else build from source)"
    install_soros_from_source
  else
    install_soros_from_source
  fi
  write_soros_desktop_entry
}

# Starts Soros (and so its Time watcher) at login, via Omarchy's user autostart file.
soros_autostart() {
  local line="exec-once = uwsm-app -- $BIN_DIR/soros"
  if [[ -f "$HYPR_AUTOSTART" ]] && grep -qF "$BIN_DIR/soros" "$HYPR_AUTOSTART"; then
    info "Soros already starts at login."
    return 3
  fi
  run mkdir -p "$(dirname "$HYPR_AUTOSTART")"
  if [[ "$DRY_RUN" == 1 ]]; then
    info "[dry-run] append '$line' to $HYPR_AUTOSTART"
  else
    printf '\n# Soros desktop app + Time watcher (added by omarchy-setup)\n%s\n' "$line" >>"$HYPR_AUTOSTART"
  fi
}

# ---------------------------------------------------------------- summary

summary() {
  printf '\n%s==> Summary%s\n' "$B" "$N"
  local s
  for s in "${DONE[@]}"; do printf '    %s✓%s %s\n' "$G" "$N" "$s"; done
  for s in "${SKIPPED[@]}"; do printf '    %s-%s %s (already done / skipped)\n' "$Y" "$N" "$s"; done
  for s in "${FAILED[@]}"; do printf '    %s✗%s %s\n' "$R" "$N" "$s"; done

  cat <<'EOF'

==> Finish by hand (one time)
    1. Dropbox:      open Dropbox from the launcher (Super+Space) and sign in.
    2. Spotify:      run `spotatui` in a terminal and follow its Spotify login steps (Premium needed).
    3. Claude:       open Claude Desktop from the launcher, or run `claude` in a terminal, and sign in.
    4. Soros:        open Soros, enter your server address and token, then turn on the Time watcher
                     (it lives in the tray icon and starts at login from now on).
    5. Obsidian:     open Obsidian (Super+Shift+O) and open your vault (e.g. from your Dropbox folder).
    6. Omarchy:      press Super+K to see every keyboard shortcut. See OMARCHY-CHEATSHEET.md in the repo.

    Re-run the same one-line command any time: it skips what's done and updates Soros and Strata.
EOF
  if [[ ${#FAILED[@]} -gt 0 ]]; then
    printf '\n%s%s step(s) failed. Scroll up for the error, fix it, and re-run.%s\n' "$R" "${#FAILED[@]}" "$N"
    return 1
  fi
}

main() {
  printf '%sOmarchy setup for Oliver%s%s\n' "$B" "$N" "$([[ "$DRY_RUN" == 1 ]] && echo ' (dry run)')"
  preflight
  task "yay (AUR helper)"                   install_yay
  task "Apps from Arch repos"               install_pacman_pkgs
  task "Apps from AUR"                      install_aur_pkgs
  task "Claude Code (terminal)"             install_claude_code
  task "Claude Desktop setup"               claude_desktop_setup
  task "GitHub sign-in"                     github_login
  task "Strata browser"                     install_strata
  task "Soros desktop app"                  install_soros
  task "Start Soros at login"               soros_autostart
  summary
}

main "$@"
