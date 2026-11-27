#!/bin/bash
# chroot-equivalent: outer fakeroot-sysv (starts faked, sets FAKEROOTKEY/LD_PRELOAD),
# inner env adds libfakechroot in front + FAKECHROOT_BASE, then host /usr/sbin/chroot
# (its chroot(2) is faked by libfakechroot, so no privilege needed).
ARCHROOT=${ARCHROOT:-$HOME/bayouos/m0/root.x86_64}
TOOLS=$HOME/bayouos/.tools/root
M0HOME=${M0HOME:-/tmp/m0home}
mkdir -p "$M0HOME" "$ARCHROOT/tmp"
FCHROOT=$TOOLS/usr/lib/x86_64-linux-gnu/fakechroot/libfakechroot.so
FFAKEROOT=$TOOLS/usr/lib/x86_64-linux-gnu/libfakeroot/libfakeroot-sysv.so
exec $TOOLS/usr/bin/fakeroot-sysv -l $FFAKEROOT -f $TOOLS/usr/bin/faked-sysv -- \
  env LD_PRELOAD=$FCHROOT:$FFAKEROOT \
  FAKECHROOT_BASE=$ARCHROOT FAKECHROOT_CMD_SUBST=':' \
  HOME=$M0HOME TMPDIR=/tmp \
  PATH=/usr/bin:/bin:/usr/sbin:/sbin \
  /usr/sbin/chroot "$ARCHROOT" "$@"
