#!/bin/bash
set -x
B=/home/dylanr/bayouos
WORK=$B/distro/work-woven
mkdir -p $WORK/mnt2
modprobe nbd max_part=8 || true
qemu-nbd --disconnect /dev/nbd0 2>/dev/null || true
sleep 1
qemu-nbd --connect /dev/nbd0 $WORK/target.qcow2
sleep 2
mount -o ro /dev/nbd0p1 $WORK/mnt2
ls -la $WORK/mnt2/boot/
cp $WORK/mnt2/boot/vmlinuz-linux $WORK/vmlinuz-target
cp $WORK/mnt2/boot/initramfs-linux-fallback.img $WORK/initramfs-target
umount $WORK/mnt2
qemu-nbd --disconnect /dev/nbd0
echo KERNEL-EXTRACTED
qemu-system-x86_64 -accel kvm -cpu host -machine q35 -m 8192 -smp 4 -no-reboot -display none \
  -nic user,model=virtio-net-pci \
  -kernel $WORK/vmlinuz-target -initrd $WORK/initramfs-target \
  -append "root=/dev/vda1 rw console=ttyS0,115200 console=tty0" \
  -drive file=$WORK/target.qcow2,if=virtio,format=qcow2 \
  -serial file:$WORK/stage2-serial.log
echo WEAVE2-QEMU-EXIT:$?
