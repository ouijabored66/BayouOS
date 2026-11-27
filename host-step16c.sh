#!/bin/bash
# BayouOS host step 16c: finish the AUR builds.
# Order: eventemitter (checkdep of python-steam) -> install it ->
# steam/hhd/protonplus/faugus/heroic-bin -> install inputs+steam ->
# protonup-qt. adjustor is skipped: hhd replaces it upstream.
set -x
R=/home/dylanr/bayouos/m0/root.x86_64
AURD=/home/dylanr/bayouos/distro/aur
mountpoint -q $R/proc || mount -t proc proc $R/proc
mountpoint -q $R/sys || mount --rbind /sys $R/sys
mountpoint -q $R/dev || mount --rbind /dev $R/dev
mkdir -p $R/mnt/bayouos
mountpoint -q $R/mnt/bayouos || mount --bind /home/dylanr/bayouos $R/mnt/bayouos
chroot $R pacman -S --needed --noconfirm python-pytest
cp $AURD/PINNED $AURD/PINNED.bak16c
run_pass() {
  grep -E "^#|^($1) " $AURD/PINNED.bak16c > $AURD/PINNED
  chroot $R su build -c "export MAKEFLAGS=-j16; cd /mnt/bayouos && bash distro/aur/build-aur.sh"
  return $?
}
run_pass "python-gevent-eventemitter"
E=$?
chroot $R bash -c "pacman -U --noconfirm /mnt/bayouos/distro/archlive/custompkgs/python-gevent-eventemitter-*.pkg.tar.zst"
UE=$?
run_pass "python-steam|hhd|protonplus|faugus-launcher|heroic-games-launcher-bin"
A=$?
chroot $R bash -c "pacman -U --noconfirm /mnt/bayouos/distro/archlive/custompkgs/python-inputs-*.pkg.tar.zst /mnt/bayouos/distro/archlive/custompkgs/python-steam-*.pkg.tar.zst"
U=$?
run_pass "protonup-qt"
B=$?
mv $AURD/PINNED.bak16c $AURD/PINNED
( cd /home/dylanr/bayouos/distro/archlive/custompkgs && chroot $R su build -c "cd /mnt/bayouos/distro/archlive/custompkgs && repo-add bayouos-local.db.tar.gz *.pkg.tar.zst" )
echo "STEP16C-EXIT E:$E UE:$UE A:$A U:$U B:$B"
