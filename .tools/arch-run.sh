#!/bin/bash
# Run any Arch-root binary without root (fakeroot for fake uid/gid/chown).
ARCHROOT=${ARCHROOT:-$HOME/bayouos/m0/root.x86_64}
TOOLS=$HOME/bayouos/.tools/root
export LD_LIBRARY_PATH=$ARCHROOT/usr/lib:/usr/lib/x86_64-linux-gnu
exec $TOOLS/usr/bin/fakeroot-sysv \
  -l $TOOLS/usr/lib/x86_64-linux-gnu/libfakeroot/libfakeroot-sysv.so \
  -f $TOOLS/usr/bin/faked-sysv -- \
  env LD_LIBRARY_PATH=$ARCHROOT/usr/lib:/usr/lib/x86_64-linux-gnu \
  CURL_CA_BUNDLE=$ARCHROOT/etc/ssl/certs/ca-certificates.crt \
  SSL_CERT_FILE=$ARCHROOT/etc/ssl/certs/ca-certificates.crt \
  "$@"
