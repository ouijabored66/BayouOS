#!/bin/bash
# Run Arch bootstrap pacman on $ARCHROOT without root (fakeroot + --root).
ARCHROOT=${ARCHROOT:-$HOME/bayouos/m0/root.x86_64}
TOOLS=$HOME/bayouos/.tools/root
export LD_LIBRARY_PATH=$ARCHROOT/usr/lib:/usr/lib/x86_64-linux-gnu
exec $TOOLS/usr/bin/fakeroot-sysv \
  -l $TOOLS/usr/lib/x86_64-linux-gnu/libfakeroot/libfakeroot-sysv.so \
  -f $TOOLS/usr/bin/faked-sysv -- \
  env LD_LIBRARY_PATH=$ARCHROOT/usr/lib:/usr/lib/x86_64-linux-gnu \
  CURL_CA_BUNDLE=$ARCHROOT/etc/ssl/certs/ca-certificates.crt \
  $ARCHROOT/usr/bin/pacman --root $ARCHROOT \
  --config /home/ouijabored66/bayouos/m0/pacman-m0.conf \
  --dbpath $ARCHROOT/var/lib/pacman \
  --cachedir $ARCHROOT/var/cache/pacman/pkg \
  --gpgdir $ARCHROOT/etc/pacman.d/gnupg \
  --hookdir $ARCHROOT/etc/pacman.d/hooks \
  --logfile $ARCHROOT/var/log/pacman.log \
  "$@"
