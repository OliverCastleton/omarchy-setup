# omarchy-setup

Oliver's one-line setup for a fresh [Omarchy](https://omarchy.org) machine (Arch Linux + Hyprland).

## Run it

Install Omarchy first, log in, open a terminal (**Super + Return**) and paste:

```bash
curl -fsSL https://raw.githubusercontent.com/OliverCastleton/omarchy-setup/main/install.sh | bash
```

It asks for your sudo password once and opens a browser to sign in to GitHub. Nothing else needs typing.

Want to see what it would do first? Add `DRY_RUN=1`:

```bash
curl -fsSL https://raw.githubusercontent.com/OliverCastleton/omarchy-setup/main/install.sh | DRY_RUN=1 bash
```

## What it installs

| What | How |
|---|---|
| Firefox (until Strata is ready), Obsidian, mpv (audio + video), Python + pipx, Git, GitHub CLI | Arch repos (`pacman`) |
| GitHub Desktop (`github-desktop-bin`), spotatui (`spotatui-bin`, Spotify in the terminal), Dropbox, Claude Desktop (`claude-desktop`: Chat, Cowork, Claude Code) | AUR (`yay`) |
| Claude Code (terminal) | official installer from claude.ai |
| Claude Desktop login fix | writes `--password-store=gnome-libsecret` to `~/.config/claude-desktop-flags.conf` so you stay signed in; warns if `/dev/kvm` is missing (Cowork needs VT-x/AMD-V enabled in the BIOS) |
| Strata browser | the installer in [OliverCastleton/strata](https://github.com/OliverCastleton/strata) (`packaging/arch/install.sh`); skipped until Strata has a release |
| Soros desktop app (with the Time watcher) | latest AppImage from Soros releases, or built from source while there are no releases. Starts at login. |

Omarchy already ships the terminal, Neovim, Chromium, file manager, screenshots and more. This script doesn't change any of that.

## Re-running

Run the same command again any time. Every step checks first and skips what's done, and Soros and Strata are updated to their latest versions. If a step fails, the others still run, the summary shows what failed, and you can just re-run.

## Finish by hand (one time)

The script never sees passwords or tokens. At the end it reminds you to:

1. **Dropbox**: open it from the launcher (Super + Space) and sign in.
2. **Spotify**: run `spotatui` and follow its login steps (needs Spotify Premium).
3. **Claude**: open Claude Desktop from the launcher (or run `claude`) and sign in. Cowork's first start downloads about 1.2 GB.
4. **Soros**: open it, enter your server address and token, and turn on the Time watcher. It sits in the tray and starts at login.
5. **Obsidian**: open your vault (Super + Shift + O).

New to Omarchy? Read [OMARCHY-CHEATSHEET.md](OMARCHY-CHEATSHEET.md).

## Where things go

- Source checkouts: `~/.local/src/soros`, `~/.local/src/strata`
- Soros app: `~/.local/bin/soros`, launcher entry in `~/.local/share/applications/soros.desktop`
- Autostart: one `exec-once` line appended to `~/.config/hypr/autostart.conf`

## Testing

```bash
shellcheck install.sh tests/dry-run.sh && bash tests/dry-run.sh
```

The test runs the script against stubbed `pacman`/`yay`/`gh` on any Linux machine: a fresh-machine dry run, a re-run where everything is already set up, and a failing step.
