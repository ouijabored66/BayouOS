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

# BayouOS first-boot experience (SPEC UPDATE 27, 2026-11-28):
# boot straight into Arch — the Bedrock init menu countdown is
# pointless friction on a single-init distro (the installer-side
# finalize rewrite of this value did not land on the first Claw
# install, so it is baked into the payload here) — and never run
# systemd-firstboot: the payload's machine-id starts
# "uninitialized", which triggers its blue console "Initial
# Setup" screen demanding a typed timezone before the installer
# appears. Calamares and KDE handle everything it would ask.
sed -i 's/^timeout = .*/timeout = 0/' /mnt/target/bedrock/etc/bedrock.conf
grep -q '^timeout = 0' /mnt/target/bedrock/etc/bedrock.conf || fail bedrock-timeout
mkdir -p /mnt/target/bedrock/strata/arch/etc/systemd/system
ln -sf /dev/null /mnt/target/bedrock/strata/arch/etc/systemd/system/systemd-firstboot.service

echo "squashing woven tree..."
chmod 4755 /mnt/target/bedrock/strata/arch/usr/bin/unix_chkpwd || fail unix_chkpwd-chmod
[ "$(stat -c %a /mnt/target/bedrock/strata/arch/usr/bin/unix_chkpwd)" = 4755 ] || fail unix_chkpwd-mode
mksquashfs /mnt/target /tmp/bayouos-root.sfs \
  -comp zstd -Xcompression-level 3 -noappend \
  -e proc sys dev run tmp mnt \
  || fail mksquashfs
ls -la /tmp/bayouos-root.sfs

mkdir -p /tmp/serve
mv /tmp/bayouos-root.sfs /tmp/serve/
cd /tmp/serve || fail cd
echo "WEAVE-STAGE3-SERVE-READY port=$SERVE_PORT"
exec python3 -m http.server "$SERVE_PORT" --bind 0.0.0.0
