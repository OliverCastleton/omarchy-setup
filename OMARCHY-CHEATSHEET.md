# Omarchy cheatsheet

Omarchy is Arch Linux set up with **Hyprland**, a tiling window manager: windows don't overlap, they split the screen automatically. Almost everything is done with the keyboard, using the **Super** key (the Windows key).

The one shortcut to remember: **Super + K** shows every shortcut.

## Everyday

| Keys | Does |
|---|---|
| Super + Space | Launch an app (type its name) |
| Super + Alt + Space | Omarchy menu (install apps, themes, settings, updates) |
| Super + Escape | System menu (lock, sleep, restart, shut down) |
| Super + Return | Terminal |
| Super + Shift + Return | Browser |
| Super + Shift + F | File manager |
| Super + Shift + O | Obsidian |
| Super + W | Close the window |
| Super + K | Show all shortcuts |

## Windows and workspaces

Workspaces are like separate desktops, numbered 1 to 10. Put one project per workspace.

| Keys | Does |
|---|---|
| Super + 1 ... 0 | Go to workspace 1 ... 10 |
| Super + Shift + 1 ... 0 | Move the window to workspace 1 ... 10 |
| Super + Tab | Next workspace |
| Super + arrows | Move focus between windows |
| Super + Shift + arrows | Swap windows |
| Super + T | Float / tile the window |
| Super + F | Full screen |
| Super + J | Switch the split between side-by-side and stacked |
| Drag with Super + left mouse | Move a window; Super + right mouse resizes |

## Screenshots and handy tools

| Keys | Does |
|---|---|
| Print | Screenshot (pick an area) |
| Alt + Print | Screen recording |
| Super + Ctrl + E | Emoji picker |
| Super + Comma | Dismiss notification |
| Super + Ctrl + N | Night light on/off |
| Super + Shift + Ctrl + Space | Change theme |

## Keeping it updated

- Update everything: Omarchy menu (Super + Alt + Space) → Update, or run `omarchy update` in a terminal.
- Install more apps: Omarchy menu → Install, or `omarchy pkg add <name>` (Arch repos) / `omarchy pkg aur add <name>` (AUR).
- Re-run the setup script to update Soros and Strata.

## Where your config lives

| File | For |
|---|---|
| `~/.config/hypr/bindings.conf` | Your own shortcuts |
| `~/.config/hypr/monitors.conf` | Screens, resolution, scaling |
| `~/.config/hypr/input.conf` | Keyboard layout, mouse, touchpad |
| `~/.config/hypr/autostart.conf` | Apps started at login (Soros is added here) |
| `~/.config/waybar/` | The top bar |

Edit these, save, and Hyprland reloads them by itself. Leave files under `~/.local/share/omarchy/` alone, because updates overwrite them.

Shortcuts are from Omarchy's own config files (Dec 2026). If one doesn't match, Super + K shows what your version uses.
