#!/bin/bash
# Boot m0/disk.qcow2 with KVM. Disk is the root (rootdisk=/dev/vda).
# Usage: qemu-m0disk-kvm.sh <console-log> <extra-cmdline> [share]
#   share = "share" attaches the 9p hostroot (mount_tag=hostroot).
# Stdin is /dev/null. Caller wraps with timeout.
set -u
LOG="$1"
EXTRA="${2:-}"
SHARE="${3:-}"
M0=$HOME/bayouos/m0
if [ -x /usr/bin/qemu-system-x86_64 ]; then
  QEMU=(/usr/bin/qemu-system-x86_64)
else
  QEMU=("$HOME/bayouos/.tools/qemu-run.sh")
fi
APPEND="console=ttyS0 rootdisk=/dev/vda rw"
[ -n "$EXTRA" ] && APPEND="$APPEND $EXTRA"
ARGS=(
  -accel kvm -cpu host -M pc -m 4096 -smp 4
  -kernel "$M0/root.x86_64/boot/vmlinuz-linux"
  -initrd "$M0/initramfs-m0disk.img"
  -append "$APPEND"
  -drive "file=$M0/disk.qcow2,format=qcow2,if=virtio"
  -netdev user,id=net0 -device virtio-net-pci,netdev=net0
  -device virtio-rng-pci
  -display none -serial "file:$LOG" -monitor none -nodefaults -no-reboot
)
if [ "$SHARE" = "share" ]; then
  ARGS+=(
    -fsdev "local,id=hostroot,path=$M0/root.x86_64,security_model=none"
    -device virtio-9p-pci,fsdev=hostroot,mount_tag=hostroot
  )
fi
exec "${QEMU[@]}" "${ARGS[@]}" < /dev/null
