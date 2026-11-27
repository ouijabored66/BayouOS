#!/bin/sh
# BayouOS install payload, stage 3: squash the woven target tree and
# serve it to the host. Runs as root INSIDE the build VM booted from
# the live ISO with the woven target disk attached (NOT booted).
#
# The host fetches http://localhost:$SERVE_PORT/bayouos-root.sfs via
# the slirp hostfwd (see build-woven-root.sh) and installs it as
# archlive/airootfs/usr/local/share/bayouos/bayouos-root.sfs.
set -u

TARGET_DISK=${TARGET_DISK:-/dev/vda}
SERVE_PORT=${SERVE_PORT:-8123}

fail() { echo "weave-stage3: $*" >&2; exit 1; }

mkdir -p /mnt/target
mount "${TARGET_DISK}1" /mnt/target || fail mount

echo "squashing woven tree..."
mksquashfs /mnt/target /tmp/bayouos-root.sfs \
  -comp zstd -Xcompression-level 3 \
  -e proc sys dev run tmp mnt \
  || fail mksquashfs
ls -la /tmp/bayouos-root.sfs

mkdir -p /tmp/serve
mv /tmp/bayouos-root.sfs /tmp/serve/
cd /tmp/serve || fail cd
echo "WEAVE-STAGE3-SERVE-READY port=$SERVE_PORT"
exec python3 -m http.server "$SERVE_PORT" --bind 0.0.0.0
