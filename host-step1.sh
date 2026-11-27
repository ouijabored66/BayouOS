#!/bin/bash
set -x
R=/home/dylanr/bayouos/m0/root.x86_64
chroot $R id build >/dev/null 2>&1 || chroot $R useradd -m -u 1000 -s /usr/bin/bash build
mountpoint -q $R/proc || mount -t proc proc $R/proc
mountpoint -q $R/sys || mount --rbind /sys $R/sys
mountpoint -q $R/dev || mount --rbind /dev $R/dev
mkdir -p $R/mnt/bayouos
mountpoint -q $R/mnt/bayouos || mount --bind /home/dylanr/bayouos $R/mnt/bayouos
chroot $R pacman -Sy --noconfirm
chroot $R pacman -S --needed --noconfirm base-devel extra-cmake-modules libglvnd ninja qt6-tools qt6-translations kcoreaddons kpmcore libpwquality qt6-declarative qt6-svg yaml-cpp git
chroot $R su build -c "cd /mnt/bayouos && bash distro/aur/build-aur.sh"
echo STEP1-EXIT:$?
