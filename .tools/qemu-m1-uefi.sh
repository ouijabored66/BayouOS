#!/bin/bash
# UEFI boot of the BayouOS live ISO. Serial log is the proof channel.
# Usage: qemu-m1-uefi.sh <iso> <serial-log>
set -u
ISO="$1"
LOG="$2"
VARS="$(dirname "$LOG")/OVMF_VARS_m1.fd"
cp -f /usr/share/OVMF/OVMF_VARS_4M.fd "$VARS"
exec /usr/bin/qemu-system-x86_64 \
  -accel kvm -cpu host -M q35 -m 4096 -smp 4 \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file="$VARS" \
  -cdrom "$ISO" -boot d \
  -netdev user,id=net0 -device virtio-net-pci,netdev=net0 \
  -display none -serial "file:$LOG" -monitor none -nodefaults -no-reboot \
  < /dev/null
