#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ $EUID == 0 ]]; then echo 'Run as your desktop user without sudo.'; exit 1; fi
uid=$(id -u)
if [[ ${1:-} == --remove ]]; then
    systemctl --user disable --now zincwolf-client.service
    sudo systemctl disable --now zincwolf.socket
    sudo rm -f /etc/systemd/system/zincwolf{.socket,@.service} /usr/local/lib/zincwolf/sensor.py
    rm -f ~/.config/systemd/user/zincwolf-client.service ~/.local/share/applications/altglide-dashboard.desktop
    rm -f ~/.local/lib/zincwolf/{client.py,shortcuts.py,dashboard.py,overlay.py,Strip.qml,camera.py,Camera.qml}
    sudo systemctl daemon-reload
    systemctl --user daemon-reload
    exit
fi
/usr/bin/python3 -c 'import os,sensor,dbus,overlay,dashboard; assert all(os.path.exists(p) for p in (sensor.PAD, sensor.KEYBOARD))'
/usr/bin/python3 -m unittest -v
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/bin/python3 -I camera.py --check
echo 'Installing a restricted input reader for the built-in keyboard and touchpad.'
sudo -v
stage=$(mktemp -d)
trap 'rm -f "$stage/zincwolf.socket" "$stage/zincwolf@.service"; rmdir "$stage"' EXIT
for unit in zincwolf.socket zincwolf@.service; do
    sed "s/USER_ID/$uid/g" "$unit" > "$stage/$unit"
    if ! cmp -s "$stage/$unit" "/etc/systemd/system/$unit"; then
        sudo install -m644 "$stage/$unit" "/etc/systemd/system/$unit"
    fi
done
systemctl --user stop zincwolf-client.service 2>/dev/null || true
sudo install -Dm644 sensor.py /usr/local/lib/zincwolf/sensor.py
sudo systemctl daemon-reload
sudo systemctl enable zincwolf.socket
sudo systemctl restart zincwolf.socket
install -Dm644 -t ~/.local/lib/zincwolf client.py shortcuts.py dashboard.py overlay.py Strip.qml camera.py Camera.qml
install -d ~/.local/share/applications
cat > ~/.local/share/applications/altglide-dashboard.desktop <<EOF
[Desktop Entry]
Type=Application
Name=AltGlide Dashboard
Comment=Customize touchpad shortcuts
Exec=/usr/bin/python3 -I "$HOME/.local/lib/zincwolf/dashboard.py"
Icon=preferences-desktop-keyboard-shortcuts
Terminal=false
Categories=Settings;Utility;
EOF
install -Dm644 zincwolf-client.service ~/.config/systemd/user/zincwolf-client.service
if [[ ! -e ~/.config/zincwolf/actions.json ]]; then install -Dm644 actions.json ~/.config/zincwolf/actions.json; fi
systemctl --user daemon-reload
systemctl --user enable zincwolf-client.service
systemctl --user restart zincwolf-client.service || { sudo journalctl -b -u "zincwolf@*" -n 18 --no-pager; exit 1; }
sleep 1
systemctl --user is-active --quiet zincwolf-client.service || { journalctl --user -u zincwolf-client -n 10; exit 1; }
echo 'Open AltGlide Dashboard from the application menu to customize your strip.'
if [[ -n ${DISPLAY:-} || -n ${WAYLAND_DISPLAY:-} ]]; then
    /usr/bin/python3 -I "$HOME/.local/lib/zincwolf/dashboard.py"
fi
