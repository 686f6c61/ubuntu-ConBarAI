#!/usr/bin/env bash
# Smoke test del artefacto real de Release, también ejecutado en PR/CI.
# Ejecutar únicamente en un runner Ubuntu desechable.
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${1:-$DIR/dist}"

# Las mismas dependencias que exige install.sh (incluyendo PyGObject + cairo).
sudo apt-get update -qq
sudo apt-get install -y python3-gi python3-cairo python3-gi-cairo \
  gir1.2-vte-2.91 gir1.2-ayatanaappindicator3-0.1 wmctrl xdotool tmux libnotify-bin
/usr/bin/python3 -c "import cairo, gi, gi._gi_cairo"

bash "$DIR/scripts/build-appimage.sh" "$OUT"

FAKE="$(mktemp -d)"
trap 'rm -rf "$FAKE"' EXIT
mkdir -m 700 "$FAKE/run"

# Evita el bus y la sesión real del runner. AppImage no requiere FUSE ni GUI.
env -u DBUS_SESSION_BUS_ADDRESS HOME="$FAKE" XDG_RUNTIME_DIR="$FAKE/run" \
  CONBARAI_INSTALL_ONLY=1 "$OUT/ConBarAI-x86_64.AppImage" --appimage-extract-and-run

APP="$FAKE/.local/share/conbarai/app"
test -x "$FAKE/.local/bin/conbarai"
test -x "$APP/oc-drop"
test "$(readlink -f "$FAKE/.local/bin/conbarai")" = "$APP/conbarai"
test -f "$FAKE/.local/share/applications/conbarai.desktop"
/usr/bin/python3 - "$FAKE" <<'PY'
import json
import sys
from pathlib import Path

home = Path(sys.argv[1])
settings = json.loads((home / ".config/oc-drop/settings.json").read_text())
assert Path(settings["workdir"]).is_dir()
assert Path(settings["workdir"]).is_relative_to(home)
PY

echo "instalacion desde AppImage verificada"
