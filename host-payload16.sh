#!/bin/bash
# BayouOS host step: payload transaction for build 16 (Dylan's
# decision 2026-11-27: HHD + all deferred apps).
# pacman --root install into the payload stratum:
#   waydroid (official extra) + the locally built packages:
#   hhd, hhd-ui, protonplus, protonup-qt (+ python-inputs,
#   python-steam from bayouos-local), faugus-launcher,
#   heroic-games-launcher-bin.
# waydroid-image joins in payload16b once its system zip verifies.
set -x
R=/home/dylanr/bayouos/m0/root.x86_64
P=/tmp/payload7/bedrock/strata/arch
mountpoint -q $R/proc || mount -t proc proc $R/proc
mountpoint -q $R/sys || mount --rbind /sys $R/sys
mountpoint -q $R/dev || mount --rbind /dev $R/dev
mkdir -p $R/mnt/bayouos $R/mnt/payload7
mountpoint -q $R/mnt/bayouos || mount --bind /home/dylanr/bayouos $R/mnt/bayouos
mountpoint -q $R/mnt/payload7 || mount --bind /tmp/payload7 $R/mnt/payload7
sed 's/^CheckSpace/#CheckSpace/' /tmp/payload7/bedrock/strata/arch/etc/pacman.conf > /tmp/pacman-payload.conf
printf '\n[bayouos-local]\nSigLevel = Never\nServer = file:///mnt/bayouos/distro/archlive/custompkgs\n' >> /tmp/pacman-payload.conf
cp /tmp/pacman-payload.conf $R/tmp/pacman-payload.conf
chroot $R pacman --root /mnt/payload7/bedrock/strata/arch --config /tmp/pacman-payload.conf -Sy --noconfirm waydroid hhd hhd-ui protonplus protonup-qt faugus-launcher heroic-games-launcher-bin python-inputs python-steam
TX_EXIT=$?
# verify
ls -la $P/usr/bin/waydroid $P/usr/bin/hhd $P/usr/bin/protonplus $P/usr/bin/faugus-launcher 2>&1 | head -6
ls $P/usr/share/applications/ | grep -iE "heroic|faugus|proton"
ls $P/usr/lib/systemd/system/ | grep -iE "hhd|waydroid"
echo PAYLOAD16-EXIT:$TX_EXIT
