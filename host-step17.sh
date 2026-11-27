#!/bin/bash
# BayouOS host step: build 17 wiring (Dylan's decision 2026-11-27:
# Claw on-screen-keyboard panel button, plasma-keyboard).
# Places into the payload stratum:
#   usr/local/bin/bayouos-toggle-keyboard       (KWin DBus toggle)
#   usr/share/applications/bayouos-toggle-keyboard.desktop
#   usr/local/bin/bayouos-claw-first-login      (panel button setup)
#   usr/lib/systemd/user/bayouos-claw-first-login.service
#   usr/local/bin/bayouos-profile-select        (updated: Claw branch
#     seeds kwinrc InputMethod + enables the first-login unit)
# and mirrors profile-select to the repo profile master.
set -x
S=/tmp/payload7/bedrock/strata/arch

cat > $S/usr/local/bin/bayouos-toggle-keyboard <<'EOF_TOGGLE'
#!/bin/sh
# BayouOS: toggle the on-screen keyboard via KWin's VirtualKeyboard
# D-Bus API (org.kde.KWin, /VirtualKeyboard). Used by the Claw
# profile's panel button; a no-op without a running KWin Wayland.
QDBUS=$(command -v qdbus6 || command -v qdbus)
[ -n "$QDBUS" ] || exit 1
VIS=$("$QDBUS" org.kde.KWin /VirtualKeyboard org.kde.kwin.VirtualKeyboard.visible 2>/dev/null)
if [ "$VIS" = "true" ]; then
  "$QDBUS" org.kde.KWin /VirtualKeyboard org.kde.kwin.VirtualKeyboard.setActive false >/dev/null 2>&1
else
  "$QDBUS" org.kde.KWin /VirtualKeyboard org.kde.kwin.VirtualKeyboard.setActive true >/dev/null 2>&1
  "$QDBUS" org.kde.KWin /VirtualKeyboard org.kde.kwin.VirtualKeyboard.forceActivate >/dev/null 2>&1
fi
EOF_TOGGLE
chmod 755 $S/usr/local/bin/bayouos-toggle-keyboard

cat > $S/usr/share/applications/bayouos-toggle-keyboard.desktop <<'EOF_DESKTOP'
[Desktop Entry]
Type=Application
Name=On-Screen Keyboard
Comment=Show or hide the on-screen keyboard
Exec=/usr/local/bin/bayouos-toggle-keyboard
Icon=input-keyboard-virtual
Terminal=false
Categories=Utility;Accessibility;
EOF_DESKTOP
chmod 644 $S/usr/share/applications/bayouos-toggle-keyboard.desktop

cat > $S/usr/local/bin/bayouos-claw-first-login <<'EOF_FIRSTLOGIN'
#!/bin/sh
# BayouOS Claw profile: one-time per-user setup. Enabled for all users
# by bayouos-profile-select on Claw hardware only; self-checks the DMI
# product so it never acts on a desktop. Adds the on-screen-keyboard
# button (org.kde.plasma.icon widget) to the panel, like the PikaOS
# panel button, and makes sure plasma-keyboard is the input method.
set -u
MARKER="$HOME/.config/bayouos/claw-panel-done"
[ -e "$MARKER" ] && exit 0
case "$(cat /sys/class/dmi/id/product_name 2>/dev/null)" in
  *Claw*|*A1M*) ;;
  *) exit 0 ;;
esac
kwriteconfig6 --file kwinrc --group Wayland --key InputMethod /usr/share/applications/org.kde.plasma.keyboard.desktop
JS='var ps = panels(); if (ps.length) { var w = ps[0].addWidget("org.kde.plasma.icon"); w.currentConfigGroup = ["General"]; w.writeConfig("url", "file:///usr/share/applications/bayouos-toggle-keyboard.desktop"); }'
ok=1
for i in $(seq 1 30); do
  if qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$JS" >/dev/null 2>&1; then ok=0; break; fi
  sleep 2
done
[ $ok -eq 0 ] || exit 0
mkdir -p "$(dirname "$MARKER")"
touch "$MARKER"
EOF_FIRSTLOGIN
chmod 755 $S/usr/local/bin/bayouos-claw-first-login

mkdir -p $S/usr/lib/systemd/user
cat > $S/usr/lib/systemd/user/bayouos-claw-first-login.service <<'EOF_UNIT'
[Unit]
Description=BayouOS Claw first-login setup (on-screen keyboard panel button)
After=plasma-plasmashell.service

[Service]
Type=oneshot
ExecStart=/usr/local/bin/bayouos-claw-first-login

[Install]
WantedBy=default.target
EOF_UNIT
chmod 644 $S/usr/lib/systemd/user/bayouos-claw-first-login.service

cat > $S/usr/local/bin/bayouos-profile-select <<'EOF_PROFILE'
#!/bin/sh
# BayouOS first-boot hardware profile select (spec §7.2).
# Runs once via bayouos-profile-select.service, before sddm.
#   Claw (DMI product_name matches): Gamescope default session,
#     hhd + thermald enabled, plasma-keyboard as the Wayland input
#     method, and the Claw first-login unit (panel keyboard button).
#   Everything else (desktop profile): Plasma (Wayland) default.
# SDDM reads its remembered session from /var/lib/sddm/state.conf;
# writing the [Last] section preselects the default.
set -u

PRODUCT=$(cat /sys/class/dmi/id/product_name 2>/dev/null || true)
STATE_DIR=/var/lib/sddm
STATE_FILE=$STATE_DIR/state.conf

case "$PRODUCT" in
  *Claw*|*A1M*)
    SESSION=/usr/share/wayland-sessions/gamescope-session.desktop
    systemctl enable hhd.service --no-reload 2>/dev/null || true
    systemctl enable thermald.service --no-reload 2>/dev/null || true
    systemctl --global enable bayouos-claw-first-login.service --no-reload 2>/dev/null || true
    for HOME_DIR in /home/*; do
      [ -d "$HOME_DIR" ] || continue
      KWINRC="$HOME_DIR/.config/kwinrc"
      if [ ! -e "$KWINRC" ]; then
        mkdir -p "$HOME_DIR/.config"
        printf '[Wayland]\nInputMethod=/usr/share/applications/org.kde.plasma.keyboard.desktop\n' > "$KWINRC"
        OWNER=$(stat -c '%u:%g' "$HOME_DIR")
        chown "$OWNER" "$HOME_DIR/.config" "$KWINRC"
      fi
    done
    ;;
  *)
    SESSION=/usr/share/wayland-sessions/plasma.desktop
    ;;
esac

mkdir -p "$STATE_DIR"
if [ -f "$STATE_FILE" ]; then
  if grep -q '^\[Last\]' "$STATE_FILE"; then
    sed -i 's|^Session=.*|Session='"$SESSION"'|' "$STATE_FILE"
  else
    printf '[Last]\nSession=%s\n' "$SESSION" >> "$STATE_FILE"
  fi
else
  printf '[Last]\nSession=%s\n' "$SESSION" > "$STATE_FILE"
fi

echo "bayouos-profile-select: product='${PRODUCT:-unknown}' session=$SESSION"
systemctl disable bayouos-profile-select.service --no-reload 2>/dev/null || true
EOF_PROFILE
chmod 755 $S/usr/local/bin/bayouos-profile-select
cp $S/usr/local/bin/bayouos-profile-select /home/dylanr/bayouos/distro/archlive/airootfs/usr/local/bin/bayouos-profile-select

# verify
sh -n $S/usr/local/bin/bayouos-toggle-keyboard && echo TOGGLE-SYNTAX-OK
sh -n $S/usr/local/bin/bayouos-claw-first-login && echo FIRSTLOGIN-SYNTAX-OK
sh -n $S/usr/local/bin/bayouos-profile-select && echo PROFILE-SYNTAX-OK
ls -la $S/usr/local/bin/bayouos-toggle-keyboard $S/usr/local/bin/bayouos-claw-first-login $S/usr/lib/systemd/user/bayouos-claw-first-login.service $S/usr/share/applications/bayouos-toggle-keyboard.desktop
grep -c "plasma.keyboard\|claw-first-login" $S/usr/local/bin/bayouos-profile-select
echo STEP17-DONE
