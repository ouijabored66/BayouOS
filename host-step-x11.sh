#!/bin/bash
# BayouOS host step: build the X11 session packages (Dylan's decision
# 2026-11-27: X11 default session, Gamescope secondary).
#   1. AUR kwin-x11 6.7.5-5 (pinned, via distro/aur/build-aur.sh)
#   2. bayouos-plasma-x11-session (local PKGBUILD: startplasma-x11 +
#      plasmax11.desktop from Arch's 6.7.5 packages)
# Both land in distro/archlive/custompkgs/ + bayouos-local repo db.
# Runs inside the Arch build chroot, same pattern as host-step1.sh.
set -x
R=/home/dylanr/bayouos/m0/root.x86_64
chroot $R id build >/dev/null 2>&1 || chroot $R useradd -m -u 1000 -s /usr/bin/bash build
mountpoint -q $R/proc || mount -t proc proc $R/proc
mountpoint -q $R/sys || mount --rbind /sys $R/sys
mountpoint -q $R/dev || mount --rbind /dev $R/dev
mkdir -p $R/mnt/bayouos
mountpoint -q $R/mnt/bayouos || mount --bind /home/dylanr/bayouos $R/mnt/bayouos
chroot $R pacman -Sy --noconfirm
# Pre-install kwin-x11's depends + makedepends as root: makepkg -s would
# call sudo for missing deps, and the build user has no passwordless
# sudo in the chroot (the calamares build never hit this because
# host-step1.sh pre-installed its deps the same way).
chroot $R pacman -S --needed --noconfirm aurorae breeze plasma-activities kauth kcmutils kcolorscheme kconfig kcoreaddons kcrash kdeclarative kdecoration kglobalaccel kglobalacceld kguiaddons ki18n kirigami kitemmodels knewstuff knighttime knotifications kpackage kquickcharts kscreenlocker kservice ksvg kwidgetsaddons kwindowsystem kxmlgui lcms2 libcanberra libdisplay-info libdrm libepoxy libqaccessibilityclient-qt6 libx11 libxcb libxi libxkbcommon libxkbcommon-x11 mesa libplasma qt6-5compat qt6-base qt6-declarative qt6-sensors qt6-svg qt6-tools wayland xcb-util-cursor xcb-util-keysyms xcb-util-wm extra-cmake-modules kdoctools plasma-wayland-protocols python wayland-protocols
# KDE signing keys for the build user, imported from the pinned snapshot.
chroot $R su build -c "rm -rf /tmp/keys && mkdir -p /tmp/keys && tar -xzf /mnt/bayouos/distro/aur/kwin-x11/kwin-x11.tar.gz -C /tmp/keys kwin-x11/keys && gpg --import /tmp/keys/kwin-x11/keys/pgp/*.asc"
# Build kwin-x11 only (PINNED narrowed for this run, then restored).
cp /home/dylanr/bayouos/distro/aur/PINNED /home/dylanr/bayouos/distro/aur/PINNED.bak-x11
grep -E '^(#|kwin-x11)' /home/dylanr/bayouos/distro/aur/PINNED.bak-x11 > /home/dylanr/bayouos/distro/aur/PINNED
chroot $R su build -c "export MAKEFLAGS=-j16; cd /mnt/bayouos && bash distro/aur/build-aur.sh"
AUR_EXIT=$?
mv /home/dylanr/bayouos/distro/aur/PINNED.bak-x11 /home/dylanr/bayouos/distro/aur/PINNED
# Local session package.
chroot $R su build -c "cd /mnt/bayouos/distro/aur/bayouos-plasma-x11-session && makepkg -d --noconfirm && mv -f *.pkg.tar.zst /mnt/bayouos/distro/archlive/custompkgs/"
SES_EXIT=$?
( cd /home/dylanr/bayouos/distro/archlive/custompkgs && chroot $R su build -c "cd /mnt/bayouos/distro/archlive/custompkgs && repo-add bayouos-local.db.tar.gz *.pkg.tar.zst" )
echo STEPX11-EXIT:$AUR_EXIT/$SES_EXIT
