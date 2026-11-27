#!/bin/bash
# M0 VM boot helper: Arch root via 9p, slirp net, serial console to a log file.
# Usage: qemu-m0.sh <initrd> <m0run-script-or-empty> <console-log> [extra -append text]
# Stdin is /dev/null; caller wraps with `timeout`.
INITRD="$1"; M0RUN="$2"; LOG="$3"; EXTRA="$4"
M0=$HOME/bayouos/m0
APPEND="console=ttyS0 root=hostroot rw"
[ -n "$M0RUN" ] && APPEND="$APPEND m0run=$M0RUN"
[ -n "$EXTRA" ] && APPEND="$APPEND $EXTRA"
exec $HOME/bayouos/.tools/qemu-run.sh \
  -accel tcg -M pc -m 4096 -smp 4 \
  -kernel $M0/root.x86_64/boot/vmlinuz-linux \
  -initrd "$INITRD" \
  -append "$APPEND" \
  -fsdev local,id=hostroot,path=$M0/root.x86_64,security_model=none \
  -device virtio-9p-pci,fsdev=hostroot,mount_tag=hostroot \
  -netdev user,id=net0 -device virtio-net-pci,netdev=net0 \
  -display none -serial file:"$LOG" -nodefaults -no-reboot \
  < /dev/null
