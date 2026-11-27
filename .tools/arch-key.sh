#!/bin/bash
ARCHROOT=${ARCHROOT:-$HOME/bayouos/m0/root.x86_64}
TOOLS=$HOME/bayouos/.tools/root
export LD_LIBRARY_PATH=$ARCHROOT/usr/lib:/usr/lib/x86_64-linux-gnu
M0HOME=${M0HOME:-/tmp/m0home}
mkdir -p "$M0HOME"
exec $TOOLS/usr/bin/fakeroot-sysv \
  -l $TOOLS/usr/lib/x86_64-linux-gnu/libfakeroot/libfakeroot-sysv.so \
  -f $TOOLS/usr/bin/faked-sysv -- \
  env LD_LIBRARY_PATH=$ARCHROOT/usr/lib:/usr/lib/x86_64-linux-gnu \
  PATH=$ARCHROOT/usr/bin:$ARCHROOT/bin:/usr/bin:/bin \
  MAKEPKG_LIBRARY=$ARCHROOT/usr/share/makepkg \
  HOME=$M0HOME GNUPGHOME=$ARCHROOT/etc/pacman.d/gnupg \
  CURL_CA_BUNDLE=$ARCHROOT/etc/ssl/certs/ca-certificates.crt \
  bash $ARCHROOT/usr/bin/pacman-key \
  --config $ARCHROOT/etc/pacman.conf \
  --gpgdir $ARCHROOT/etc/pacman.d/gnupg "$@"
