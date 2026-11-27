#!/bin/bash
# BayouOS host step 16: build the deferred AUR packages (Dylan's
# decision 2026-11-27: HHD + all deferred apps in build 16).
# PINNED-narrowed passes inside the Arch build chroot, same pattern
# as host-step-x11.sh. Pass A: no AUR interdeps. Then the two AUR-only
# python deps are installed into the chroot, Pass B builds protonup-qt.
# Pass C: hhd-ui (git + npm, slowest, isolated so it cannot block A/B).
set -x
R=/home/dylanr/bayouos/m0/root.x86_64
AURD=/home/dylanr/bayouos/distro/aur
chroot $R id build >/dev/null 2>&1 || chroot $R useradd -m -u 1000 -s /usr/bin/bash build
mountpoint -q $R/proc || mount -t proc proc $R/proc
mountpoint -q $R/sys || mount --rbind /sys $R/sys
mountpoint -q $R/dev || mount --rbind /dev $R/dev
mkdir -p $R/mnt/bayouos
mountpoint -q $R/mnt/bayouos || mount --bind /home/dylanr/bayouos $R/mnt/bayouos
chroot $R pacman -Sy --noconfirm
# Pre-install every official dep + makedepend as root (build user has
# no passwordless sudo in the chroot).
chroot $R pacman -S --needed --noconfirm base-devel git unzip python-build python-installer python-setuptools python-wheel python-babel python-evdev python-rich python-yaml python-xlib python-dbus libusb python-pyserial lsof python-pyroute2 python-gobject python-fuse python-cachetools python-certifi python-gevent python-lxml python-protobuf python-pycryptodomex python-requests python-six python-vdf python-wsproto python-zstandard gtk4 json-glib libadwaita libarchive libgee libnotify libsoup3 libyaml sdl3 which meson vala gettext python-pillow python-psutil icoextract libmanette gtk3 nss alsa-lib libcups nspr at-spi2-core pyside6 python-pyxdg qt6-tools electron asar libxss npm
PREP=$?
cp $AURD/PINNED $AURD/PINNED.bak16
run_pass() {
  grep -E "^#|^($1) " $AURD/PINNED.bak16 > $AURD/PINNED
  chroot $R su build -c "export MAKEFLAGS=-j16; cd /mnt/bayouos && bash distro/aur/build-aur.sh"
  return $?
}
run_pass "python-inputs|python-steam|hhd|adjustor|protonplus|faugus-launcher|heroic-games-launcher-bin"
A=$?
# Install the AUR-only python deps into the chroot for protonup-qt.
chroot $R pacman -U --noconfirm /mnt/bayouos/distro/archlive/custompkgs/python-inputs-*.pkg.tar.zst /mnt/bayouos/distro/archlive/custompkgs/python-steam-*.pkg.tar.zst
U=$?
run_pass "protonup-qt"
B=$?
run_pass "hhd-ui"
C=$?
mv $AURD/PINNED.bak16 $AURD/PINNED
( cd /home/dylanr/bayouos/distro/archlive/custompkgs && chroot $R su build -c "cd /mnt/bayouos/distro/archlive/custompkgs && repo-add bayouos-local.db.tar.gz *.pkg.tar.zst" )
echo "STEP16-EXIT prep:$PREP A:$A U:$U B:$B C:$C"
