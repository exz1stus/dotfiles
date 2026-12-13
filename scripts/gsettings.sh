#!/usr/bin/env bash
# GTK apps read these from dconf; libadwaita apps follow color-scheme.
g() { gsettings set org.gnome.desktop.interface "$@"; }
g color-scheme      'prefer-dark'
g gtk-theme         'adw-gtk3-dark'
g icon-theme        'Papirus-Dark'
g cursor-theme      'Bibata-Modern-Ice'
g cursor-size       24
g font-name         'Noto Sans 10'
g monospace-font-name 'JetBrainsMono Nerd Font 10'
