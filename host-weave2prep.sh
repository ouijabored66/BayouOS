#!/bin/bash
set -x
B=/home/dylanr/bayouos
WORK=$B/distro/work-woven
R=$B/m0/root.x86_64
modprobe nbd max_part=8 || true
qemu-nbd --disconnect /dev/nbd0 2>/dev/null || true
sleep 1
qemu-nbd --connect /dev/nbd0 $WORK/target.qcow2
sleep 2
mkdir -p $WORK/target-mnt
mount /dev/nbd0p1 $WORK/target-mnt
mountpoint -q $R/mnt/target || mount --bind $WORK/target-mnt $R/mnt/target
cat > $WORK/target-mnt/etc/mkinitcpio-weave.conf <<'CFGEOF'
MODULES=(virtio_pci virtio_blk virtio_net btrfs)
BINARIES=()
FILES=()
HOOKS=(base udev modconf block filesystems fsck)
CFGEOF
chroot $R arch-chroot /mnt/target mkinitcpio -c /etc/mkinitcpio-weave.conf -g /boot/initramfs-weave.img -k /boot/vmlinuz-linux
echo MKINIT-EXIT:$?
cp $WORK/target-mnt/boot/initramfs-weave.img $WORK/initramfs-target
chown dylanr $WORK/initramfs-target
umount $R/mnt/target
umount $WORK/target-mnt
qemu-nbd --disconnect /dev/nbd0
echo WEAVE2PREP-DONE
