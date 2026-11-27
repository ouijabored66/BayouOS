#!/bin/sh
# BayouOS install step: give the installer's chroot a real userland.
# Runs in the LIVE environment (dontChroot: true), after unpackfs,
# before every chrooted job (bedrock-finalize, users, initcpio,
# bootloader, services, ...).
#
# The pre-woven Bedrock root is a skeleton: its /usr/bin holds only
# Bedrock's static busybox applet symlinks (no ln, no mkinitcpio,
# no grub-install, no systemctl) and it has no /lib64 loader path,
# so Calamares jobs that chroot into the target and run target
# programs fail ("chroot: failed to run command 'ln'" — M2 install
# test, 2026-11-27). The full Arch userland exists in the arch
# stratum. Bind it over the skeleton for the install session only:
#   stratum/usr     -> target/usr   (all real binaries + /usr/lib)
#   stratum/usr/lib -> target/lib   (libraries)
#   stratum/usr/lib -> target/lib64 (dynamic loader path)
#   stratum/usr/bin -> target/bin   (real tools, NOT busybox — below)
#   skeleton /lib/modules -> target/lib/modules (see below)
#
# The /bin bind matters as much as /usr: without it the chroot's
# /bin is the skeleton's busybox, and busybox applets shadow the
# real tools for any script that resolves them via /bin or with
# /bin early in PATH. Two M2 defects traced to this: mkinitcpio
# silently produced library-less initramfs images because its
# library resolver runs `ldd`, whose shebang is #!/bin/bash and
# bash did not exist in the chroot; and the swap/homesubvols
# scripts got full-output `blkid` text instead of the bare UUID
# (busybox blkid ignores -o value), writing malformed fstab lines.
#
# The modules bind matters: Bedrock keeps the real kernel module
# trees at the ROOT (/lib/modules) — the stratum's copy of the
# stock kernel's tree is an empty stub (the hijack moved it). If
# /lib is bound to the stratum alone, mkinitcpio finds no modules
# for the stock kernel ("module not found: 'usbhid'", "No modules
# were added to the image") and the initcpio job fails.
#
# The skeleton modules are captured into a staging bind BEFORE
# /lib is overlaid, and the staging bind is made private. An
# earlier version bound a view of the whole target root first and
# read the modules from it afterwards — but with shared mount
# propagation, the /lib overlay propagated into that view too, so
# the "skeleton" modules read back as the stratum stub and the
# stock kernel still failed. Staging + make-private is immune.
#
# /etc, /boot, /home, /var, /bedrock stay the target's own, so file
# writes still land in Bedrock's shared root. The binds are runtime
# mounts only; bayouos-chroot-cleanup.sh removes them before the
# umount job. Nothing on the installed disk changes.
set -eu

ROOT=
for d in /tmp/calamares-root-*; do
  if [ -d "$d/bedrock/strata/arch/usr" ]; then
    ROOT=$d
    break
  fi
done
[ -n "$ROOT" ] || { echo "chroot-prepare: no Calamares target root found" >&2; exit 1; }

STRATUM=$ROOT/bedrock/strata/arch
[ -x "$STRATUM/usr/bin/ln" ] || { echo "chroot-prepare: stratum userland incomplete" >&2; exit 1; }

# Capture the skeleton's real module trees before overlaying /lib.
STAGE=/tmp/bayouos-skel-modules
mkdir -p "$STAGE"
mount --bind "$ROOT/lib/modules" "$STAGE"
mount --make-private "$STAGE" 2>/dev/null || true

mount --bind "$STRATUM/usr" "$ROOT/usr"
mount --bind "$STRATUM/usr/lib" "$ROOT/lib"
mkdir -p "$ROOT/lib64"
mount --bind "$STRATUM/usr/lib" "$ROOT/lib64"
mount --bind "$STRATUM/usr/bin" "$ROOT/bin"
mount --bind "$STAGE" "$ROOT/lib/modules"

# Smoke tests: the command that failed before (ln), the dynamic
# loader path every stratum binary needs, and at least one complete
# module tree (real index + real module files; the stratum stub of
# the stock kernel has neither) visible through the bound /lib.
chroot "$ROOT" /usr/bin/ln --version >/dev/null 2>&1 \
  || { echo "chroot-prepare: chrooted ln still fails" >&2; exit 1; }
chroot "$ROOT" /usr/bin/true \
  || { echo "chroot-prepare: chrooted true fails (loader path?)" >&2; exit 1; }
# bash must exist in the chroot (mkinitcpio's ldd has a #!/bin/bash
# shebang; without bash every library lookup silently fails and the
# initramfs comes out without ld-linux/libc — unbootable), and ldd
# must functionally resolve a real binary's libraries.
chroot "$ROOT" /bin/bash --version >/dev/null 2>&1 \
  || { echo "chroot-prepare: chrooted bash fails (/bin bind?)" >&2; exit 1; }
chroot "$ROOT" /usr/bin/ldd /usr/lib/initcpio/busybox 2>/dev/null | grep -q 'libc\.so' \
  || { echo "chroot-prepare: ldd cannot resolve busybox libraries" >&2; exit 1; }
FOUND=
for d in "$ROOT"/lib/modules/*/; do
  if [ -s "${d}modules.dep.bin" ] \
     && [ "$(find "$d" -name '*.ko.zst' -print 2>/dev/null | head -5 | wc -l)" -eq 5 ]; then
    FOUND=1
  fi
done
[ -n "$FOUND" ] \
  || { echo "chroot-prepare: no complete module tree visible in chroot /lib/modules" >&2; exit 1; }
# The stock kernel specifically must resolve a module through the
# bound tree — this is the exact operation mkinitcpio failed on.
STOCK=$(basename "$(ls -d "$ROOT"/lib/modules/*/ | grep -v zen | grep -v lts | head -1)")
[ -n "$STOCK" ] && chroot "$ROOT" /usr/bin/modinfo -k "$STOCK" usbhid >/dev/null 2>&1 \
  || { echo "chroot-prepare: modinfo cannot resolve stock kernel modules" >&2; exit 1; }

echo "chroot-prepare: stratum userland bound over $ROOT; chroot smoke tests pass"
