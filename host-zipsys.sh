#!/bin/bash
set -u
W=$HOME/bayouos/distro/aur/waydroid-image/upstream
OUT="$W/lineage-20.0-20260927-VANILLA-waydroid_x86_64-system.zip"
URL="https://downloads.sourceforge.net/project/waydroid/images/system/lineage/waydroid_x86_64/lineage-20.0-20260927-VANILLA-waydroid_x86_64-system.zip"
rm -f "$OUT"
for i in $(seq 1 40); do
  curl -sL -C - --fail -o "$OUT" "$URL" && break
  sleep 3
done
got=$(sha256sum "$OUT" | cut -d" " -f1)
[ "$got" = "053552725bf4ae25e2d3f7e6f1947203294aa9d73dc17fe1f3abe646e5d3bd8a" ] && echo "SYSZIP-OK" || echo "SYSZIP-BAD got=$got"
