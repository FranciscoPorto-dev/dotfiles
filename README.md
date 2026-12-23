# dotfiles

My CachyOS + [niri](https://github.com/YaLTeR/niri) desktop, set up to look and feel like macOS.

## System

| | |
|---|---|
| **OS** | CachyOS (Arch-based) |
| **Compositor** | niri |
| **Bar, Dock, Spotlight, lock screen** | MacShell, through [macshell-niri](https://github.com/FranciscoPorto-dev/macshell-niri) |
| **Accent picker** (hold a letter) | [accent-hold](https://github.com/FranciscoPorto-dev/accent-hold) |
| **Own widgets** | [Quickshell](https://quickshell.org): control centre, to-do list, wallpaper picker, dynamic island, video lock screen |
| **Shell / terminal** | fish / Ghostty |
| **Editor** | Neovim (lazy.nvim, started from [neovim-for-newbs](https://github.com/cpow/neovim-for-newbs)) |
| **Colours** | pywal, from the wallpaper or a fixed palette |
| **Fonts** | Inter for the interface, Hack Nerd Font Mono in the terminal |

## Structure

```
.
├── .config/
│   ├── niri/         # split by topic in cfg/: keybinds, rules, displays, autostart, ...
│   ├── quickshell/   # my own widgets, one folder each
│   ├── macbar/ macdock/ macshell/   # MacShell settings
│   ├── waybar/       # older bar styles, still selectable with bar-mode
│   ├── wal/          # pywal templates and colour schemes
│   ├── fish/ ghostty/ alacritty/ nvim/ fastfetch/
│   ├── dunst/ fuzzel/ swayosd/ vicinae/ hypr/ (hypridle only)
│   └── fontconfig/ pipewire/ systemd/ xdg-desktop-portal/ ...
├── .local/bin/       # scripts used by the keybinds
├── nixos/            # my previous NixOS setup, no longer in use
└── sync.sh           # copies the live configs into this repo
```

Some scripts worth a look:

| Script | What it does |
|---|---|
| `bar-mode` | Switches between MacShell, the dynamic island and the Waybar styles |
| `wallpaper` | Picks pictures, videos and Wallpaper Engine scenes, and recolours the desktop to match |
| `nap` | MacBook-style sleep that keeps the computer reachable |
| `pip-sticky` | Makes the picture-in-picture player follow you to every workspace |
| `icloud` | Mounts iCloud Drive with rclone, with an encrypted config |
| `screensaver`, `idle-guard` | Video screensaver and lock that waits while something is playing |

## Using it

Copy what you want into the same place in your home folder; there's no installer. A few things are specific to my
machine:

- `niri/cfg/display.kdl` has my monitors. Get your names from `niri msg outputs`.
- Some paths contain `/home/franciscoc`, mainly in the Waybar styles.
- MacShell and accent-hold aren't included here. Install them from their own repositories.

`./sync.sh` updates the repo from the computer. It copies only the files it lists and stops if something looks like a
password or key.

## Previous setup

Until late 2026 this was a NixOS + niri + Noctalia desktop. `nixos/`, and the helix, kitty, zed, btop and starship configs,
are left from then. The complete old setup is at commit
[`65fc12c`](https://github.com/FranciscoPorto-dev/dotfiles/tree/65fc12c).
