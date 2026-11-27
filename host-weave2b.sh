#!/bin/bash
WORK=/home/dylanr/bayouos/distro/work-woven
rm -f $WORK/stage2-serial.log
qemu-system-x86_64 -accel kvm -cpu host -machine q35 -m 8192 -smp 4 -no-reboot -display none \
  -nic user,model=virtio-net-pci \
  -kernel $WORK/vmlinuz-target -initrd $WORK/initramfs-target \
  -append "root=/dev/vda1 rw console=ttyS0,115200" \
  -drive file=$WORK/target.qcow2,if=virtio,format=qcow2 \
  -serial file:$WORK/stage2-serial.log
echo WEAVE2-QEMU-EXIT:$?
