# dotfiles — CachyOS + native Hyprland (Catppuccin Mocha)

Fresh machine:
```sh
sudo pacman -S --needed git
git clone <your-repo-url> ~/.dotfiles
~/.dotfiles/install.sh          # FULL=1 ~/.dotfiles/install.sh also installs packages/pacman.txt
```
Configs in `home/` are symlinked into `~` by GNU Stow — edit them in place, then `git commit`.
New app config:  `mv ~/.config/foo ~/.dotfiles/home/.config/ && cd ~/.dotfiles && stow -R -t ~ home`

| Piece            | Package                           | Config                         |
|------------------|-----------------------------------|--------------------------------|
| Compositor       | hyprland (Lua config) + uwsm      | `hypr/hyprland.lua`, `hypr/conf/*.lua`, `uwsm/env` |
| Bar              | waybar (4 presets, `waybar-launch NAME`) | `waybar/modules.jsonc`, `waybar/presets/*/` |
| Launcher / menus | rofi                              | `rofi/config.rasi`             |
| Notifications    | swaync (+ control center)         | `swaync/`                      |
| Volume/brightness popups | swayosd                   | —                              |
| Wallpaper        | awww                              | `~/.local/bin/wallpaper`       |
| Lock / idle      | hyprlock / hypridle               | `hypr/hyprlock.conf`, `hypr/hypridle.conf` |
| Power menu       | wlogout                           | `wlogout/`                     |
| Network          | nm-applet (tray), networkmanager_dmenu, nm-connection-editor | `networkmanager-dmenu/` |
| Bluetooth        | blueman                           | —                              |
| Sound            | pipewire + wireplumber, pavucontrol | —                            |
| Keyboard layout  | us + ua, Alt+Shift toggles (xkeyboard-config) | `hypr/conf/input.lua`; `hyprland/language` in every waybar preset |
| Clipboard        | cliphist                          | —                              |
| Screenshots      | hyprshot                          | → `~/Pictures/Screenshots`     |
| Polkit           | hyprpolkitagent (user service)    | —                              |

## Keybinds (SUPER = Windows key)
| Keys | Action |
|---|---|
| SUPER + Return | terminal (kitty) |
| SUPER + Space | app launcher |
| SUPER + R / Tab | run command / window switcher |
| SUPER + E / B | files (dolphin) / browser |
| SUPER + V | clipboard history |
| SUPER + W | Wi-Fi / network menu |
| SUPER + N | notification center (volume, brightness, quick buttons) |
| SUPER + Escape | power menu (lock, logout, suspend, reboot, shutdown) |
| SUPER + L | lock screen |
| SUPER + Q | close window |
| SUPER + F / M | fullscreen / maximize |
| SUPER + T / C / P | toggle floating / center / pseudotile |
| SUPER + J | toggle split direction |
| SUPER + arrows (or H, K) | move focus |
| SUPER + SHIFT + arrows | move window |
| SUPER + CTRL + arrows | resize window |
| SUPER + drag left / right mouse | move / resize window |
| SUPER + 1..0 | go to workspace |
| SUPER + SHIFT + 1..0 | move window to workspace (ALT = silently) |
| SUPER + S / SHIFT + S | scratchpad / send to scratchpad |
| Print / SHIFT+Print / SUPER+Print | screenshot region / screen / window |
| SUPER + SHIFT + C | color picker |
| SUPER + SHIFT + W | random wallpaper from ~/Pictures/Wallpapers |
| SUPER + SHIFT + B | restart waybar |
| SUPER + ALT + B | next waybar style (flat → islands → minimal → pills → vertical) |
| SUPER + SHIFT + R | reload Hyprland config |
| CTRL + SHIFT + Escape | btop |

Waybar: click volume → mixer, right-click → mute, scroll → volume. Click network → Wi-Fi menu,
right-click → connection editor. Click bluetooth → manager, right-click → power on/off.

## Rolling back
* System: boot an older snapshot from the Limine menu, or `sudo snapper list` / `sudo snapper rollback N`.
* Configs: `git log` / `git checkout`; pre-install originals are in `~/.dotfiles-backup/<date>/`
  and `~/.config.pre-rice-2026-12-13/`.
