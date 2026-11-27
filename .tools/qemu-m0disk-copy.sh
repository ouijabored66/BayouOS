#!/bin/bash
# M0 copy-stage boot: 9p Arch root + blank qcow2 attached as /dev/vda.
# Usage: qemu-m0disk-copy.sh <m0run-script> <console-log>
# Stdin is /dev/null; caller wraps with `timeout`.
M0RUN="$1"; LOG="$2"
M0=$HOME/bayouos/m0
APPEND="console=ttyS0 root=hostroot rw"
[ -n "$M0RUN" ] && APPEND="$APPEND m0run=$M0RUN"
exec $HOME/bayouos/.tools/qemu-run.sh \
  -accel tcg -M pc -m 4096 -smp 4 \
  -kernel $M0/root.x86_64/boot/vmlinuz-linux \
  -initrd $M0/initramfs-m0disk.img \
  -append "$APPEND" \
  -fsdev local,id=hostroot,path=$M0/root.x86_64,security_model=none \
  -device virtio-9p-pci,fsdev=hostroot,mount_tag=hostroot \
  -drive file=$M0/disk.qcow2,format=qcow2,if=virtio \
  -netdev user,id=net0 -device virtio-net-pci,netdev=net0 \
  -display none -serial file:"$LOG" -nodefaults -no-reboot \
  < /dev/null
