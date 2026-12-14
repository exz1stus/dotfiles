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
| Pro-audio / DAW  | pipewire-jack, realtime-privileges, reaper, qpwgraph (`scripts/audio.sh`, list in `packages/audio.txt`) | `pipewire/jack.conf.d/10-low-latency.conf` |
| Clipboard        | cliphist                          | —                              |
| Screenshots      | hyprshot                          | → `~/Pictures/Screenshots`     |
| Polkit           | hyprpolkitagent (user service)    | —                              |

## Keybinds and actions (SUPER = Windows key)
Everything a key can do is an **action**, defined once with an id, a description and its default keys:

| File | What lives there |
|---|---|
| `hypr/actions/*.lua` | action definitions (built-ins in `core.lua`). New tools add their own file here instead of calling `hl.bind` |
| `hypr/keymap.json` | your changes: rebinds (`"keys"`) and your own command actions (`"actions"`); written by `keybinds`, fine to edit by hand |
| `hypr/conf/actions.lua` | the API (`Actions.define`, `Actions.group`, `Actions.run`): loads the above, binds everything, flags conflicts |

| How | What |
|---|---|
| SUPER + / (again to close), or "Keybindings" in the launcher | keyboard + list: click a key to see or change what it does, "＋ New action" for a shell command, Keys/Run/Edit on every row |
| SUPER + SHIFT + / | rofi palette: run any action by name |
| `keybinds list` / `run ID` / `bind ID "SUPER + Y"` / `reset ID` | the same from a terminal |
| `keybinds add "Say hi" "notify-send hi" --key "SUPER + U"` / `remove ID` | add or delete your own command |

A new action in a tool's own file, `hypr/actions/mytool.lua`:
```lua
local def = Actions.group("My tool")
def{ "mytool.toggle", "Toggle my tool", "SUPER + U", cmd = "mytool --toggle" }
def{ "mytool.panel",  "Open its panel", nil,         cmd = "mytool-gui", app = true }   -- no key; still in rofi
```
Tools can read every action, its keys and any conflicts from `$XDG_RUNTIME_DIR/hypr-actions.json`
(rewritten on every config reload) and run one with `hyprctl eval 'Actions.run("mytool.toggle")'`.

Waybar: click volume → mixer, right-click → mute, scroll → volume. Click network → Wi-Fi menu,
right-click → connection editor. Click bluetooth → manager, right-click → power on/off.

## Rolling back
* System: boot an older snapshot from the Limine menu, or `sudo snapper list` / `sudo snapper rollback N`.
* Configs: `git log` / `git checkout`; pre-install originals are in `~/.dotfiles-backup/<date>/`
  and `~/.config.pre-rice-2026-12-13/`.
