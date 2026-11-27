#!/bin/sh
# BayouOS install step: remove the chroot-prepare bind mounts from
# the target before Calamares' umount job runs. Runs in the LIVE
# environment (dontChroot: true). Best-effort: a mount that is
# already gone is not an error.
set -u

for d in /tmp/calamares-root-*; do
  [ -d "$d/bedrock/strata/arch" ] || continue
  umount -l "$d/lib/modules" 2>/dev/null || true
  umount -l "$d/bin" 2>/dev/null || true
  umount -l "$d/lib64" 2>/dev/null || true
  umount -l "$d/lib" 2>/dev/null || true
  umount -l "$d/usr" 2>/dev/null || true
  echo "chroot-cleanup: binds removed under $d"
done
umount -l /tmp/bayouos-skel-modules 2>/dev/null || true
rmdir /tmp/bayouos-skel-modules 2>/dev/null || true
umount -l /tmp/bayouos-targetview 2>/dev/null || true
rmdir /tmp/bayouos-targetview 2>/dev/null || true
exit 0
