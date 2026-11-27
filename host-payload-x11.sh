#!/bin/bash
# BayouOS payload addition (2026-11-27): the Plasma X11 session.
# Build-11 verification found the payload has kwin_wayland only --
# no kwin_x11, no /usr/share/xsessions -- so the spec's default
# session (Plasma X11, spec section 7.2) does not exist on installed
# systems. Install kwin-x11 + plasma-workspace-x11 into the arch
# stratum using the build chroot's pacman --root (the proven
# host-payload.sh method), then stage the BayouOS session files
# that so far only existed in the live airootfs:
#   - usr/local/bin/bayouos-profile-select (+ unit, enabled)
#   - usr/share/wayland-sessions/gamescope-session.desktop
set -u
M=/tmp/payload7
T=$M/bedrock/strata/arch
BUILD=/home/dylanr/bayouos/m0/root.x86_64
AIROOTFS=/home/dylanr/bayouos/distro/archlive/airootfs

fail() { echo "X11-PAYLOAD-FAIL: $*" >&2; exit 1; }

mountpoint -q "$M" || fail "payload disk not mounted at $M"
[ -d "$T/usr" ] || fail "arch stratum missing"

sed 's/^CheckSpace/#CheckSpace/' "$T/etc/pacman.conf" \
  > "$BUILD/tmp/pacman-payload.conf" || fail "config"

mkdir -p "$BUILD/mnt/payload"
mount --bind "$M" "$BUILD/mnt/payload" || fail "bind payload"

cat > "$BUILD/tmp/payload-x11.sh" << 'INNER'
#!/bin/sh
set -x
P=/mnt/payload/bedrock/strata/arch
CFG=/tmp/pacman-payload.conf
pacman --root $P --config $CFG -Sy --noconfirm
echo "SYNC-EXIT:$?"
pacman --root $P --config $CFG -Si kwin-x11 plasma-workspace-x11 | grep -E '^(Name|Version)'
echo "SI-EXIT:$?"
pacman --root $P --config $CFG -S --needed --noconfirm kwin-x11 plasma-workspace-x11
echo "INSTALL-EXIT:$?"
pacman --root $P --config $CFG -Scc --noconfirm
echo "INNER-DONE"
INNER
chmod 755 "$BUILD/tmp/payload-x11.sh"

chroot "$BUILD" /tmp/payload-x11.sh
echo "CHROOT-EXIT:$?"

# Session files from the live profile into the stratum.
install -m 755 "$AIROOTFS/usr/local/bin/bayouos-profile-select" \
  "$T/usr/local/bin/bayouos-profile-select" || fail "profile-select script"
install -m 644 "$AIROOTFS/etc/systemd/system/bayouos-profile-select.service" \
  "$T/usr/lib/systemd/system/bayouos-profile-select.service" || fail "profile-select unit"
mkdir -p "$T/etc/systemd/system/graphical.target.wants"
ln -sf /usr/lib/systemd/system/bayouos-profile-select.service \
  "$T/etc/systemd/system/graphical.target.wants/bayouos-profile-select.service" || fail "profile-select enable"
install -m 644 "$AIROOTFS/usr/share/wayland-sessions/gamescope-session.desktop" \
  "$T/usr/share/wayland-sessions/gamescope-session.desktop" || fail "gamescope session"

# The unit's ExecStartPost touches this marker; pre-create the dir.
mkdir -p "$M/var/lib/bayouos"

umount "$BUILD/mnt/payload"
echo "X11-PAYLOAD-DONE"
