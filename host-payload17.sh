#!/bin/bash
# BayouOS host step: payload transaction for build 17 (Dylan's
# decision 2026-11-27: Claw on-screen-keyboard panel button;
# keyboard = plasma-keyboard, KDE's own, official extra 6.8.3).
# pacman --root install into the payload stratum: plasma-keyboard.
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
chroot $R pacman --root /mnt/payload7/bedrock/strata/arch --config /tmp/pacman-payload.conf -Sy --noconfirm plasma-keyboard
TX_EXIT=$?
# verify
ls -la $P/usr/bin/ | grep -i keyboard
ls $P/usr/share/applications/ | grep -i keyboard
echo PAYLOAD17-EXIT:$TX_EXIT
