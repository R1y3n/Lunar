#!/usr/bin/env bash
set -euo pipefail

HERE="$(dirname "$(readlink -f "$0")")"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}"
APPS="$DATA/applications"
DBUS="$DATA/dbus-1/services"
BIN="$HOME/.local/bin"
STATE="$CONF/lunar/previous-file-manager"

if [[ "${1:-}" == "--uninstall" ]]; then
    prev="$(cat "$STATE" 2>/dev/null || true)"
    if [[ -n "$prev" && "$prev" != "lunar.desktop" ]]; then
        xdg-mime default "$prev" inode/directory
    fi
    rm -f "$DBUS/org.freedesktop.FileManager1.service" "$APPS/lunar.desktop" "$BIN/lunar"
    update-desktop-database "$APPS" 2>/dev/null || true
    echo "lunar is no longer the file manager — folders open with ${prev:-the system default} again."
    echo "(Quit lunar's background service if it is running: it exits when its last window closes.)"
    exit 0
fi

mkdir -p "$APPS" "$DBUS" "$BIN" "$(dirname "$STATE")"
chmod +x "$HERE/lunar"

if [[ ! -s "$STATE" ]]; then
    prev="$(xdg-mime query default inode/directory 2>/dev/null || true)"
    [[ "$prev" == "lunar.desktop" ]] && prev=""
    printf '%s\n' "$prev" > "$STATE"
fi

desktop() {
cat <<EOF
[Desktop Entry]
Type=Application
Version=1.0
Name=lunar
GenericName=File Manager
Comment=Holographic file manager with a native terminal
Exec=$HERE/lunar %U
Icon=$HERE/lunar.svg
Terminal=false
Categories=Utility;FileTools;FileManager;GTK;
MimeType=inode/directory;
Keywords=files;filemanager;folder;hud;lunar;terminal;
StartupNotify=true
StartupWMClass=lunar
Actions=new-window;

[Desktop Action new-window]
Name=New Window
Exec=$HERE/lunar
EOF
}
desktop > "$APPS/lunar.desktop"
desktop > "$HERE/lunar.desktop"

printf '[D-BUS Service]\nName=org.freedesktop.FileManager1\nExec=%s/lunar --service\n' "$HERE" \
    > "$DBUS/org.freedesktop.FileManager1.service"

ln -sf "$HERE/lunar" "$BIN/lunar"
update-desktop-database "$APPS" 2>/dev/null || true
xdg-mime default lunar.desktop inode/directory

echo "lunar is now the default file manager."
echo "  folders open with : $(xdg-mime query default inode/directory)"
echo "  'Show in folder'  : org.freedesktop.FileManager1 → $DBUS/org.freedesktop.FileManager1.service"
owner="$(busctl --user status org.freedesktop.FileManager1 2>/dev/null | sed -n 's/^Comm=//p' || true)"
if [[ -n "$owner" && "$owner" != "lunar" ]]; then
    echo
    echo "  note: '$owner' is running and still holds org.freedesktop.FileManager1."
    echo "        'Show in folder' switches to lunar once it exits (e.g. '$owner -q') or at next login."
fi
