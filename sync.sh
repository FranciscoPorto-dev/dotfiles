#!/usr/bin/env bash
# Copy the live configs from this computer into the repo. Only what is listed here is copied,
# and nothing already in the repo is deleted.
#   ./sync.sh          copy, then review with `git diff` and commit
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

CONFIG=(
    niri fish/config.fish fish/functions ghostty alacritty nvim fastfetch
    waybar/config.jsonc waybar/style.css waybar/scripts waybar/modes
    quickshell/{control,island,lock,todo,wallpicker,btmenu}
    macdock/settings.json macdock/pinned.json macshell/env macshell/wallpaper-hook
    wal/templates wal/colorschemes dunst fuzzel swayosd vicinae hypr/hypridle.conf
    fontconfig/fonts.conf pipewire/pipewire-pulse.conf.d xdg-desktop-portal
    chromium-themes chromium-flags.conf cursor-flags.conf obsidian/user-flags.conf
    macos-like/overrides.conf systemd/user/icloud-drive{.service,-check.service,-check.timer}
)
BIN=(
    bar-mode btmenu closewin control icloud idle-guard lockscreen lockscreen-static luciole-wal macos-like
    nap pip-sticky powermenu screensaver screensaver-bg seafari-open sysstats temp-watch todo volume
    wallpaper wallpaper-smooth waybar-peek whatsapp
)

for p in "${CONFIG[@]}"; do
    [ -e "$HOME/.config/$p" ] || { echo "skipped, not found: ~/.config/$p"; continue; }
    mkdir -p ".config/$(dirname "$p")"
    rsync -a --exclude='*.bak*' --exclude=.git --exclude=.DS_Store --exclude=__pycache__ --exclude='*.pak' \
        "$HOME/.config/$p" ".config/$(dirname "$p")/"
done
mkdir -p .local/bin
for b in "${BIN[@]}"; do cp -p "$HOME/.local/bin/$b" .local/bin/; done

find .config/nvim -type f -exec chmod 644 {} +

# without the app usage counters
mkdir -p .config/macbar
jq 'del(.appUsage)' "$HOME/.config/macbar/settings.json" > .config/macbar/settings.json
# niri matches monitors by "make model serial": keep the serial number private
sed -i -E 's/(output "ASUSTek COMPUTER INC XG27AQWMG) [A-Z0-9]+"/\1 YOUR-SERIAL"/' .config/niri/cfg/display.kdl

# last line of defence before anything gets committed
if grep -rnIiE 'BEGIN [A-Z ]*PRIVATE KEY|gh[pousr]_[A-Za-z0-9]{20}|sk-[A-Za-z0-9_-]{20}|AKIA[0-9A-Z]{16}|up[0-9]{9}|@gmail\.com' .config .local; then
    echo "!! something above looks private: check it before committing"; exit 1
fi
echo "done: review with git diff"
