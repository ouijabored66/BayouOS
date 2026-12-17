#!/bin/sh
# BayouOS install step: mirror installer-written /etc config into the
# arch stratum's /etc.
# Runs in the LIVE environment (dontChroot: true), after every
# etc-writing job (users, snapper, displaymanager, services-systemd),
# before chroot-cleanup and umount.
#
# Why: the target root Calamares writes to is Bedrock's SKELETON root.
# Its /etc is the shared etc layer, which at runtime only serves the
# files Bedrock lists as [global] in bedrock.conf (passwd, shadow,
# fstab, hostname, sudoers, ...). Everything else under /etc is read
# from the INIT STRATUM's /etc after the pivot. So installer artifacts
# that land in the skeleton /etc but are not [global] files are
# invisible on the installed system. M2 build-11 test evidence
# (2026-11-27):
#   - /etc/sudoers.d/10-installer (%wheel rule) sat in the skeleton;
#     the stratum's sudoers.d was empty -> the new user had no sudo.
#   - /etc/systemd/system/display-manager.service and the firewalld
#     dbus alias sat in the skeleton -> LightDM and firewalld stayed
#     disabled (NetworkManager worked only because the payload had
#     also enabled it inside the stratum).
#   - /etc/snapper/configs/home sat in the skeleton -> no runtime
#     snapper config for /home.
# Mirror those subtrees into bedrock/strata/arch/etc so the installed
# system sees exactly what the installer configured. Merging only:
# stratum-only files (default.target, getty wants, ...) are kept.
set -u

ROOT=
if [ -n "${1:-}" ] && [ -d "$1/bedrock/strata/arch" ]; then
  ROOT=$1
else
  for d in /tmp/calamares-root-*; do
    [ -d "$d/bedrock/strata/arch" ] && ROOT=$d
  done
fi
[ -n "$ROOT" ] || { echo "etc-mirror: no Calamares target root found" >&2; exit 1; }
STRATUM=$ROOT/bedrock/strata/arch
SRC=$ROOT/etc
DST=$STRATUM/etc
[ -d "$DST" ] || { echo "etc-mirror: stratum etc missing: $DST" >&2; exit 1; }

mirror_dir() {
  [ -d "$SRC/$1" ] || return 0
  mkdir -p "$DST/$1"
  cp -a "$SRC/$1/." "$DST/$1/"
}
mirror_file() {
  [ -f "$SRC/$1" ] || return 0
  mkdir -p "$DST/$(dirname "$1")"
  cp -a "$SRC/$1" "$DST/$1"
}

mirror_dir systemd/system
mirror_dir sudoers.d
mirror_dir snapper
mirror_dir lightdm
mirror_dir NetworkManager/conf.d
mirror_file conf.d/snapper
mirror_file pam.d/lightdm

# Assertions: the artifacts this job exists for must have landed.
fail=0
if [ -e "$SRC/systemd/system/display-manager.service" ] && [ ! -e "$DST/systemd/system/display-manager.service" ]; then
  echo "etc-mirror: display-manager.service did not land in the stratum" >&2; fail=1
fi
if [ -n "$(ls -A "$SRC/sudoers.d" 2>/dev/null)" ] && [ -z "$(ls -A "$DST/sudoers.d" 2>/dev/null)" ]; then
  echo "etc-mirror: sudoers.d did not land in the stratum" >&2; fail=1
fi
if [ -n "$(ls -A "$SRC/snapper/configs" 2>/dev/null)" ] && [ -z "$(ls -A "$DST/snapper/configs" 2>/dev/null)" ]; then
  echo "etc-mirror: snapper configs did not land in the stratum" >&2; fail=1
fi
[ "$fail" -eq 0 ] || exit 1
echo "etc-mirror: installer /etc config mirrored into the arch stratum"
