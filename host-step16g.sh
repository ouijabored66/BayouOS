#!/bin/bash
# BayouOS host step 16g: waydroid-image build + payload install +
# squash13. Run only after SYSZIP-OK (both image zips verified).
set -x
R=/home/dylanr/bayouos/m0/root.x86_64
AURD=/home/dylanr/bayouos/distro/aur
P=/tmp/payload7/bedrock/strata/arch
mountpoint -q $R/proc || mount -t proc proc $R/proc
mountpoint -q $R/sys || mount --rbind /sys $R/sys
mountpoint -q $R/dev || mount --rbind /dev $R/dev
mkdir -p $R/mnt/bayouos $R/mnt/payload7
mountpoint -q $R/mnt/bayouos || mount --bind /home/dylanr/bayouos $R/mnt/bayouos
mountpoint -q $R/mnt/payload7 || mount --bind /tmp/payload7 $R/mnt/payload7
# 1. build waydroid-image (PINNED narrowed, then restored)
cp $AURD/PINNED $AURD/PINNED.bak16g
grep -E "^#|^waydroid-image " $AURD/PINNED.bak16g > $AURD/PINNED
chroot $R su build -c "export MAKEFLAGS=-j16; cd /mnt/bayouos && bash distro/aur/build-aur.sh"
IMG=$?
mv $AURD/PINNED.bak16g $AURD/PINNED
sudo -n chown dylanr:dylanr $AURD/PINNED
# 2. payload install of waydroid-image
sed 's/^CheckSpace/#CheckSpace/' $P/etc/pacman.conf > /tmp/pacman-payload.conf
printf '\n[bayouos-local]\nSigLevel = Never\nServer = file:///mnt/bayouos/distro/archlive/custompkgs\n' >> /tmp/pacman-payload.conf
cp /tmp/pacman-payload.conf $R/tmp/pacman-payload.conf
chroot $R pacman --root /mnt/payload7/bedrock/strata/arch --config /tmp/pacman-payload.conf -Sy --noconfirm waydroid-image
TX=$?
ls -la $P/usr/share/waydroid-extra/images/
# 3. squash13
SFS=/home/dylanr/bayouos/distro/archlive/airootfs/usr/local/share/bayouos/bayouos-root.sfs
mksquashfs /tmp/payload7 "$SFS.new" -comp zstd -Xcompression-level 3 -e proc sys dev run tmp mnt && mv "$SFS.new" "$SFS"
SQ=$?
echo "STEP16G-EXIT IMG:$IMG TX:$TX SQ:$SQ SFS:$(stat -c %s "$SFS")"
