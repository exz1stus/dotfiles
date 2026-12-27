# dotfiles — CachyOS + native Hyprland (Catppuccin Mocha)

Fresh machine:
```sh
sudo pacman -S --needed git
git clone <your-repo-url> ~/.dotfiles
~/.dotfiles/install.sh          # FULL=1 ~/.dotfiles/install.sh also installs packages/pacman.txt
```
Configs in `home/` are symlinked into `~` by GNU Stow — edit them in place, then `git commit`.
`install.sh` also enables the repo's git hooks (`git config core.hooksPath hooks`).
New app config:  `mv ~/.config/foo ~/.dotfiles/home/.config/ && cd ~/.dotfiles && stow -R -t ~ home`

| Piece            | Package                           | Config                         |
|------------------|-----------------------------------|--------------------------------|
| Compositor       | hyprland (Lua config) + uwsm      | `hypr/hyprland.lua`, `hypr/conf/*.lua`, `uwsm/env` |
| Screens / workspaces | — (laptop `eDP-1` left, external right; scale per screen). With an external screen: workspaces 1-5 on it, 6-10 on the laptop; one screen alone gets all of 1-10 starting at 1. Switches live when you plug or unplug; waybar shows 1-5 (and 6-8 on the docked laptop) from these rules | `hypr/conf/monitors.lua` |
| Bar              | waybar (presets `minimal` top / `minimal-bottom`, `waybar-launch NAME`, SUPER+ALT+B flips; media island adapts to bar edge/size) | `waybar/modules.jsonc`, `waybar/presets/*/`, `~/.local/bin/waybar-media-popup` |
| Bar menus        | click the battery: power profile and an 80% charge limit; click the chip icon: live CPU / GPU load and temperature. The charge limit needs the Acer driver acer-wmi-battery-dkms (AUR) (`scripts/battery-care.sh`, list in `packages/battery-care.txt`; skipped on other laptops) | `~/.local/bin/waybar-panel`, `etc/systemd/system/battery-care.service` |
| Launcher / menus | rofi                              | `rofi/config.rasi`             |
| Notifications    | swaync (+ control center)         | `swaync/`                      |
| Volume/brightness popups | swayosd                   | —                              |
| Wallpaper        | awww                              | `~/.local/bin/wallpaper`       |
| Lock / idle      | hyprlock / hypridle               | `hypr/hyprlock.conf`, `hypr/hypridle.conf` |
| Power menu       | wlogout                           | `wlogout/`                     |
| Network          | nm-applet (tray), networkmanager_dmenu, nm-connection-editor | `networkmanager-dmenu/` |
| Bluetooth        | blueman                           | —                              |
| Sound            | pipewire + wireplumber, pavucontrol | —                            |
| Keyboard layout  | us, ua, ru, pl; Alt+Shift flips us ↔ ua only, click the bar label for all four (`kb-layout`) | `hypr/conf/input.lua`, `hypr/actions/keyboard.lua`, `waybar/menus/language.xml` |
| Pro-audio / DAW  | pipewire-jack, realtime-privileges, reaper, qpwgraph (`scripts/audio.sh`, list in `packages/audio.txt`) | `pipewire/jack.conf.d/10-low-latency.conf` |
| VPN              | tailscale (Radmin/Hamachi replacement); `tailscale up` once to log in, then `tailscale status` / `tailscale ip`; you are operator, so no sudo (`scripts/tailscale.sh`, list in `packages/tailscale.txt`; also links `/etc/resolv.conf` to the systemd-resolved stub for MagicDNS and opens udp 41641 in ufw) | — |
| Dual-boot games  | Windows NTFS drive `Kladez` mounted at `/mnt/kladez` (ntfs3, yours, exec, Windows-safe names); every Steam library on it added to Linux Steam, Proton prefixes (`compatdata`) linked to the Linux disk; turn off Windows Fast Startup (`powercfg /h off`) or it mounts read-only (`scripts/kladez.sh`) | `etc/systemd/system/mnt-kladez.mount` |
| Games workspace | each Steam game (native or Proton, found by `SteamAppId`) opens on the first empty workspace of the current screen; its other windows join it | `hypr/conf/games.lua` |
| Demo workspace | Breasts and Machine Canyon Godot windows open on workspace 5 and stay there; the current workspace is not switched | `hypr/conf/demos.lua` |
| Rust             | rustup + stable toolchain, clippy, rustfmt (`scripts/rust.sh`, list in `packages/rust.txt`) | — |
| Docker           | docker + docker-compose, started on demand by `docker.socket`; you are in the `docker` group, so no sudo (`scripts/docker.sh`, list in `packages/docker.txt`); NVIDIA GPU in containers (`gpus: all`) through nvidia-container-toolkit, skipped without the driver (`scripts/nvidia-docker.sh`, list in `packages/nvidia-docker.txt`) | — |
| Grok Build       | `grok`, xAI's coding agent CLI, from the official installer into `~/.grok`; run `grok` once to sign in (`scripts/grok.sh`) | PATH line in `fish/config.fish` |
| Clipboard        | cliphist                          | —                              |
| Reopen closed window | SUPER+SHIFT+T relaunches the last closed window (same command, terminal in its last folder; stack of 20 in `$XDG_RUNTIME_DIR`) | `hypr/actions/reopen.lua` |
| Screenshots      | hyprshot                          | → `~/Pictures/Screenshots`     |
| Polkit           | hyprpolkitagent (user service)    | —                              |
| Shell            | fish (login shell via `scripts/shell.sh`) | `fish/`                        |
| Qt theme         | qt6ct (`QT_QPA_PLATFORMTHEME`)    | `qt6ct/`                       |
| System monitor   | btop                              | `btop/`                        |
| Default apps     | —                                 | `mimeapps.list`                |
| Media preview    | mpv (video/audio, `media-preview.desktop`, OpenGL) and qView (pictures, `qview-preview` sizes the window, `scripts/qview.sh` adds Escape) — opened from Dolphin they float centered at ~half the screen with the media's aspect ratio, Escape closes (rules in `hypr/conf/rules.lua`) | `mpv/mpv.conf` `[preview]`, `mpv/preview-input.conf`, `mpv/script-opts/osc.conf`, `~/.local/bin/qview-preview` |
| Git              | git, github-cli                   | `~/.gitconfig`                 |
| Package lists    | pacman hook `zz-dotfiles-pkglist` (`scripts/pkglist-hook.sh`) | `packages/pacman.txt`, `aur.txt` — rewritten after every pacman run; commit them yourself |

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

### Current keybinds
Generated from `hypr/actions/*.lua` + `hypr/keymap.json` by `scripts/gen-keybinds.lua`
(the pre-push hook keeps it current; run it by hand any time).

<!-- BEGIN KEYBINDS: generated by scripts/gen-keybinds.lua from hypr/actions/*.lua + keymap.json; do not edit -->

**Agents**

| Keys | Action |
|---|---|
| `SUPER + A` | Toggle Claude agents desktop |
| `SUPER + CTRL + A` | New Claude agent |
| `SUPER + SHIFT + A` | Move window to agents desktop |

**Apps**

| Keys | Action |
|---|---|
| `SUPER + Enter` / `SUPER + C` | Terminal (kitty) |
| `SUPER + E` | File manager (dolphin) |
| `SUPER + B` | Browser (google-chrome-stable) |
| `SUPER + Space` | App launcher |
| `SUPER + R` | Run a command |
| `SUPER + Tab` | Window switcher |
| `SUPER + V` | Clipboard history |
| `SUPER + CTRL + Esc` / `CTRL + SHIFT + Esc` | System monitor (btop) |
| `Calculator` | Calculator |

**System**

| Keys | Action |
|---|---|
| `SUPER + /` | Show keybindings |
| `SUPER + SHIFT + /` | Run any action (rofi) |
| `SUPER + N` | Notification center |
| `SUPER + W` | Wi-Fi / network menu |
| `SUPER + SHIFT + W` | Random wallpaper |
| `SUPER + SHIFT + B` | Restart waybar |
| `SUPER + ALT + B` | Waybar top / bottom |
| `SUPER + SHIFT + C` | Color picker (copies hex) |
| `SUPER + SHIFT + R` | Reload Hyprland config |

**Session**

| Keys | Action |
|---|---|
| `SUPER + L` | Lock screen |
| `SUPER + Esc` | Power menu |

**Windows**

| Keys | Action |
|---|---|
| `SUPER + Q` | Close window |
| `SUPER + F` | Fullscreen |
| `SUPER + M` | Maximize (keep bar and gaps) |
| `SUPER + T` | Toggle floating |
| `SUPER + CTRL + C` | Center floating window |
| `SUPER + P` | Pseudotile |
| `SUPER + J` | Toggle split direction |
| `SUPER + SHIFT + P` | Pin floating window to all workspaces |
| `SUPER + left-drag` | Drag to move window |
| `SUPER + right-drag` | Drag to resize window |
| `SUPER + ←` / `SUPER + H` | Focus left |
| `SUPER + SHIFT + ←` | Move window left |
| `SUPER + →` | Focus right |
| `SUPER + SHIFT + →` | Move window right |
| `SUPER + ↑` / `SUPER + K` | Focus up |
| `SUPER + SHIFT + ↑` | Move window up |
| `SUPER + ↓` | Focus down |
| `SUPER + SHIFT + ↓` | Move window down |
| *(unbound)* | Resize window narrower |
| *(unbound)* | Resize window wider |
| `SUPER + CTRL + ↑` | Resize window shorter |
| `SUPER + CTRL + ↓` | Resize window taller |
| `SUPER + SHIFT + T` | Reopen last closed window |

**Workspaces**

| Keys | Action |
|---|---|
| `SUPER + 1…0` | Go to workspace 1–10 |
| `SUPER + SHIFT + 1…0` | Move window to workspace 1–10 |
| `SUPER + ALT + 1…0` | Send window to workspace 1–10 (stay here) |
| `SUPER + scroll down` / `SUPER + CTRL + →` | Next workspace |
| `SUPER + scroll up` / `SUPER + CTRL + ←` | Previous workspace |
| `SUPER + S` | Toggle scratchpad |
| `SUPER + SHIFT + S` | Move window to scratchpad |

**Screenshots**

| Keys | Action |
|---|---|
| `PrtSc` | Screenshot region |
| `SHIFT + PrtSc` | Screenshot screen |
| `SUPER + PrtSc` | Screenshot window |

**Media**

| Keys | Action |
|---|---|
| `Audio RaiseVolume` | Volume up |
| `Audio LowerVolume` | Volume down |
| `Audio Mute` | Mute speakers |
| `Audio MicMute` | Mute microphone |
| `Brightness Up` | Brightness up |
| `Brightness Down` | Brightness down |
| `Audio Play` / `Audio Pause` | Play / pause |
| `Audio Next` / `SUPER + Audio RaiseVolume` | Next track |
| `Audio Prev` / `SUPER + Audio LowerVolume` | Previous track |

**Discord**

| Keys | Action |
|---|---|
| `AltGr` | Discord: toggle mute (works unfocused) |
| *(unbound)* | Discord: toggle deafen (works unfocused) |

**Keyboard**

| Keys | Action |
|---|---|
| `ALT + Shift_L` / `ALT + Shift_R` / `SHIFT + Alt_L` / `SHIFT + Alt_R` | Keyboard layout us / ua |

<!-- END KEYBINDS -->

Waybar: click volume → mixer, right-click → mute, scroll → volume. Click network → Wi-Fi menu,
right-click → connection editor. Click bluetooth → manager, right-click → power on/off.

## Rolling back
* System: boot an older snapshot from the Limine menu, or `sudo snapper list` / `sudo snapper rollback N`.
* Configs: `git log` / `git checkout`; pre-install originals are in `~/.dotfiles-backup/<date>/`
  and `~/.config.pre-rice-2026-12-13/`.
