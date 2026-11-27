#!/bin/bash
# BayouOS host step 16d: final AUR build passes.
# python-steam's last missing checkdep (python-vcrpy appstream) is official;
# install it, then: steam/hhd/protonplus/faugus/heroic-bin, install
# inputs+steam into the chroot, then protonup-qt.
set -x
R=/home/dylanr/bayouos/m0/root.x86_64
AURD=/home/dylanr/bayouos/distro/aur
mountpoint -q $R/proc || mount -t proc proc $R/proc
mountpoint -q $R/sys || mount --rbind /sys $R/sys
mountpoint -q $R/dev || mount --rbind /dev $R/dev
mkdir -p $R/mnt/bayouos
mountpoint -q $R/mnt/bayouos || mount --bind /home/dylanr/bayouos $R/mnt/bayouos
chroot $R pacman -S --needed --noconfirm python-vcrpy appstream
cp $AURD/PINNED $AURD/PINNED.bak16d
run_pass() {
  grep -E "^#|^($1) " $AURD/PINNED.bak16d > $AURD/PINNED
  chroot $R su build -c "export MAKEFLAGS=-j16; cd /mnt/bayouos && bash distro/aur/build-aur.sh"
  return $?
}
run_pass "protonplus|faugus-launcher|heroic-games-launcher-bin"
A=$?
chroot $R bash -c "pacman -U --noconfirm /mnt/bayouos/distro/archlive/custompkgs/python-inputs-*.pkg.tar.zst /mnt/bayouos/distro/archlive/custompkgs/python-steam-*.pkg.tar.zst"
U=$?
run_pass "protonup-qt"
B=$?
mv $AURD/PINNED.bak16d $AURD/PINNED
sudo -n chown dylanr:dylanr $AURD/PINNED
( cd /home/dylanr/bayouos/distro/archlive/custompkgs && chroot $R su build -c "cd /mnt/bayouos/distro/archlive/custompkgs && repo-add bayouos-local.db.tar.gz *.pkg.tar.zst" )
echo "STEP16E-EXIT A:$A U:$U B:$B"
