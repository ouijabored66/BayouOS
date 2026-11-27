#!/bin/bash
# Robust resumable download of the two waydroid image zips.
set -u
W=$HOME/bayouos/distro/aur/waydroid-image/upstream
dl() {
  local url="$1" out="$2" want="$3"
  for i in $(seq 1 40); do
    curl -sL -C - --fail -o "$out" "$url" && break
    sleep 3
  done
  got=$(sha256sum "$out" | cut -d" " -f1)
  if [ "$got" = "$want" ]; then echo "ZIP-OK $out"; else echo "ZIP-BAD $out got=$got"; fi
}
dl "https://downloads.sourceforge.net/project/waydroid/images/system/lineage/waydroid_x86_64/lineage-20.0-20260927-VANILLA-waydroid_x86_64-system.zip" \
   "$W/lineage-20.0-20260927-VANILLA-waydroid_x86_64-system.zip" \
   "053552725bf4ae25e2d3f7e6f1947203294aa9d73dc17fe1f3abe646e5d3bd8a"
dl "https://downloads.sourceforge.net/project/waydroid/images/vendor/waydroid_x86_64/lineage-20.0-20261022-MAINLINE-waydroid_x86_64-vendor.zip" \
   "$W/lineage-20.0-20261022-MAINLINE-waydroid_x86_64-vendor.zip" \
   "91663c337013145208b6c533d7e1fa2a915a9864ddc8fc56966f40cd759648ac"
echo "ZIPDL-DONE"
