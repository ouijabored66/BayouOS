#!/bin/sh
# BayouOS install step: build initramfs images for ALL kernel
# presets (stock linux, linux-zen, linux-lts; default + fallback
# images). Calamares' stock initcpio job only builds the default
# preset, which left the installed system with no zen or lts
# images at all — and zen is the GRUB default entry (M2 install
# test, 2026-11-27). Runs chrooted, immediately after the
# initcpio job, while chroot-prepare's binds are still up.
set -eu

mkinitcpio -P

# Every preset must have produced its images; a silent partial
# build is how the zen/lts images went missing last time.
for img in /boot/initramfs-linux.img /boot/initramfs-linux-zen.img \
           /boot/initramfs-linux-lts.img; do
  [ -s "$img" ] || { echo "initcpioall: $img missing or empty" >&2; exit 1; }
done

echo "initcpioall: all kernel preset images built"
