# dotfiles

My personal dotfiles for a NixOS + Niri setup.

## System

- **OS:** NixOS 25.05
- **WM:** [Niri](https://github.com/YaLTeR/niri) (Wayland scrolling compositor)
- **Shell:** Fish
- **Terminal:** Ghostty / Kitty
- **Editor:** Neovim + Helix
- **Bar:** Waybar
- **Launcher:** Noctalia
- **Prompt:** Starship
- **Font:** JetBrainsMono Nerd Font

## Structure

```
.
├── .config/
│   ├── nvim/         # Neovim config (LazyVim)
│   ├── niri/         # Niri WM config
│   ├── fastfetch/    # Fastfetch config
│   ├── fish/         # Fish shell (managed by home-manager)
│   ├── ghostty/      # Ghostty terminal
│   ├── kitty/        # Kitty terminal
│   ├── alacritty/    # Alacritty terminal
│   ├── waybar/       # Waybar status bar
│   ├── helix/        # Helix editor
│   ├── btop/         # Btop resource monitor
│   ├── fuzzel/       # Fuzzel launcher
│   ├── zed/          # Zed editor
│   └── starship.toml # Starship prompt
└── nixos/
    ├── configuration.nix  # NixOS system config
    ├── home.nix           # Home Manager config
    └── flake.nix          # Nix flake
```
