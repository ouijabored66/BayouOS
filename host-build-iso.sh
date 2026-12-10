#!/bin/bash
# BayouOS M2 host ISO build, v2: build-iso.sh steps 2-4, adapted for
# this host. mkarchiso exists only inside the Arch build chroot, so it
# runs there with ~/bayouos bind-mounted in; the staged [bayouos-local]
# stanza therefore uses the chroot-visible path and SigLevel = Never
# (the unsigned local repo has no .db.sig for pacman to fetch).
set -euo pipefail

REPO_ROOT=/home/dylanr/bayouos
PROFILE=$REPO_ROOT/distro/archlive
WORK=$REPO_ROOT/distro/work-iso
STAGE=$WORK/profile
OUT=$REPO_ROOT/distro/out
BUILD=$REPO_ROOT/m0/root.x86_64
CROOT=/mnt/bayouos

PAYLOAD=$PROFILE/airootfs/usr/local/share/bayouos/bayouos-root.sfs
[ -f "$PAYLOAD" ] || { echo "missing payload: $PAYLOAD" >&2; exit 1; }
[ -f "$PROFILE/custompkgs/bayouos-local.db.tar.gz" ] || {
  echo "missing bayouos-local repo in custompkgs" >&2; exit 1; }

mkdir -p "$WORK" "$OUT"
rm -rf "$STAGE"
cp -a "$PROFILE" "$STAGE"
cat >> "$STAGE/pacman.conf" <<EOF

[bayouos-local]
SigLevel = Never
Server = file://$CROOT/distro/work-iso/profile/custompkgs
EOF

mkdir -p "$BUILD$CROOT"
mount --bind "$REPO_ROOT" "$BUILD$CROOT"
mount --bind /proc "$BUILD/proc"
mount --bind /sys "$BUILD/sys"
mount --bind /dev "$BUILD/dev"

set +e
chroot "$BUILD" /usr/sbin/mkarchiso -v \
  -w "$CROOT/distro/work-iso/mkarchiso" \
  -o "$CROOT/distro/out" \
  "$CROOT/distro/work-iso/profile"
RC=$?
set -e

CLEANUP_RC=0
umount "$BUILD/dev" "$BUILD/sys" "$BUILD/proc" "$BUILD$CROOT" || CLEANUP_RC=$?
echo "MKARCHISO-EXIT:$RC"
[ "$RC" -eq 0 ] || exit "$RC"
[ "$CLEANUP_RC" -eq 0 ] || exit "$CLEANUP_RC"
ls -la "$OUT"
echo "ISO-BUILD-DONE"
