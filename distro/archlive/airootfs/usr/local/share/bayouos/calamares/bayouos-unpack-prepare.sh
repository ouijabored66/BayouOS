#!/bin/sh
# BayouOS install step: make the payload squashfs loop-mountable.
# Runs in the LIVE environment (dontChroot: true), before unpackfs.
#
# unpackfs loop-mounts /usr/local/share/bayouos/bayouos-root.sfs.
# Through the live image's overlay root that loop setup fails
# (losetup: "No space left on device" — loop cannot use an
# overlayfs-backed file here), while the same file loop-mounts fine
# from the archiso lower mount. Bind the lower path over the
# canonical path, then prove loop setup works before unpackfs runs.
# (Root-caused in the M2 install test, 2026-11-27.)
set -eu

SRC=/usr/local/share/bayouos/bayouos-root.sfs
LOWER=/run/archiso/airootfs$SRC

[ -f "$SRC" ] || { echo "unpack-prepare: payload missing: $SRC" >&2; exit 1; }
[ -f "$LOWER" ] || { echo "unpack-prepare: lower payload missing: $LOWER" >&2; exit 1; }

mount --bind "$LOWER" "$SRC"

DEV=$(losetup -f --show "$SRC") || { echo "unpack-prepare: loop setup still failing for $SRC" >&2; exit 1; }
losetup -d "$DEV"
echo "unpack-prepare: $SRC bound to lower image; loop setup verified"
