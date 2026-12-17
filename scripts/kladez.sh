#!/usr/bin/env bash
# Shared Windows games drive "Kladez" (NTFS): mount it at /mnt/kladez with ntfs3 through a
# systemd mount unit (owned by you, executable, Windows-safe names), then make Linux Steam use
# every Steam library on it, so one copy of each game runs from Windows or from Linux (native
# or Proton). Proton prefixes (steamapps/compatdata) are linked to the Linux disk: NTFS can't
# hold them (':' in names, no Unix permissions). Windows Steam ignores that link.
# Needs sudo. Safe to run again. Skips when no drive is labelled Kladez.
set -euo pipefail
DOT="$(cd "$(dirname "$0")/.." && pwd)"
[[ $EUID -ne 0 ]] || { echo "Run as your user, not with sudo (sudo is used where needed)."; exit 1; }
LABEL=Kladez MNT=/mnt/kladez UNIT=mnt-kladez.mount
STEAM="$HOME/.local/share/Steam"

if [[ ! -e /dev/disk/by-label/$LABEL ]]; then
  echo "   no drive labelled $LABEL, skipped"; exit 0
fi
sudo -v

# 1. mount unit (uid/gid of this user)
unit=$(sed "s/uid=1000,gid=1000/uid=$(id -u),gid=$(id -g)/" "$DOT/etc/systemd/system/$UNIT")
if [[ "$unit" != "$(cat /etc/systemd/system/$UNIT 2>/dev/null)" ]]; then
  printf '%s\n' "$unit" | sudo install -Dm644 /dev/stdin /etc/systemd/system/$UNIT
  sudo systemctl daemon-reload
  mountpoint -q "$MNT" && sudo systemctl restart "$UNIT"
fi
sudo systemctl enable "$UNIT" >/dev/null 2>&1
if ! mountpoint -q "$MNT" && ! sudo systemctl start "$UNIT"; then
  sudo journalctl -u "$UNIT" -b -n 3 --no-pager -o cat || true
  cat <<'MSG'
   Could not mount Kladez. Usually Windows left it hibernated ("Fast Startup"):
   in Windows run  powercfg /h off  as admin (or Control Panel > Power Options >
   "Choose what the power buttons do" > untick "Turn on fast startup"), shut down
   fully, boot Linux and run this script again.
MSG
  exit 0
fi
if findmnt -no OPTIONS "$MNT" | tr , '\n' | grep -qx ro; then
  echo "   WARNING: $MNT is read-only (Windows hibernation / Fast Startup). Turn it off in Windows: powercfg /h off"
fi
echo "   $LABEL mounted at $MNT"

# 2. Steam libraries on the drive
mapfile -t libs < <(find "$MNT" -maxdepth 4 -type d -iname steamapps \
  -not -path '*/steamapps/*' -not -path '*/$RECYCLE.BIN/*' -not -path '*/Windows/*' 2>/dev/null | sort)
if (( ${#libs[@]} == 0 )); then
  echo "   no Steam library found on $LABEL (add one from Steam > Settings > Storage)"; exit 0
fi
mkdir -p "$STEAM/steamapps/compatdata"
for sa in "${libs[@]}"; do
  lib=$(dirname "$sa")
  [[ $(basename "$sa") == steamapps ]] || echo "   WARNING: $sa is not lowercase 'steamapps'; Linux Steam may not see it"
  cd_=$sa/compatdata
  if [[ -L $cd_ ]]; then :
  elif [[ -d $cd_ ]] && [[ -z $(ls -A "$cd_") ]]; then rmdir "$cd_"; ln -s "$STEAM/steamapps/compatdata" "$cd_"
  elif [[ -d $cd_ ]]; then echo "   WARNING: $cd_ has Proton prefixes on NTFS; move them to $STEAM/steamapps/compatdata and rerun"
  else ln -s "$STEAM/steamapps/compatdata" "$cd_"; fi
  echo "   library: $lib ($(ls "$sa"/appmanifest_*.acf 2>/dev/null | wc -l) games)"
done

# 3. register the libraries with Linux Steam (needs Steam closed and set up once)
vdf=$STEAM/steamapps/libraryfolders.vdf
if [[ ! -f $vdf ]]; then
  echo "   Steam not set up yet: start Steam, log in, quit it (Steam > Exit), run this again."
  exit 0
fi
if pgrep -x steam >/dev/null || pgrep -f 'ubuntu12_32/steam' >/dev/null; then
  echo "   Steam is running: quit it (Steam > Exit) and run this again to add the libraries."
  exit 0
fi
python3 - "$vdf" "${libs[@]}" <<'PY'
import re, shutil, sys, os
vdf, sas = sys.argv[1], sys.argv[2:]
text = open(vdf).read()
added = []
for sa in sas:
    lib = os.path.dirname(sa)
    if f'"{lib}"' in text:
        continue
    idx = max((int(n) for n in re.findall(r'^\t"(\d+)"\s*$', text, re.M)), default=-1) + 1
    entry = (f'\t"{idx}"\n\t{{\n\t\t"path"\t\t"{lib}"\n\t\t"label"\t\t""\n\t\t"contentid"\t\t"0"\n'
             f'\t\t"totalsize"\t\t"0"\n\t\t"apps"\n\t\t{{\n\t\t}}\n\t}}\n')
    end = text.rstrip().rfind("}")
    text = text[:end] + entry + text[end:]
    added.append(lib)
if added:
    shutil.copy(vdf, vdf + ".bak")
    open(vdf, "w").write(text)
for lib in added:
    print(f"   added to Steam: {lib}")
if not added:
    print("   Steam already knows these libraries")
PY
echo "   In Steam: Settings > Compatibility > enable Steam Play for all other titles (Proton for Windows-only games)."
