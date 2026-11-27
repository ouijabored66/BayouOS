#!/bin/bash
set -u
AUR=$HOME/bayouos/distro/aur
# 1. python-steam PR patch (expected sha256 70d3ba6f...)
P="$AUR/python-steam/upstream/14.patch"
WANT=70d3ba6f86f341c9b00ba43fa5feec76870bc4421e6b528e3378f9b2a7d30221
if [ ! -f "$P" ]; then
  curl -sL --fail -o "$P" "https://github.com/solsticegamestudios/steam/pull/14.patch" || rm -f "$P"
fi
if [ ! -f "$P" ]; then
  curl -sL --fail -H "Accept: application/vnd.github.patch" -o "$P" "https://api.github.com/repos/solsticegamestudios/steam/pulls/14" || rm -f "$P"
fi
if [ -f "$P" ]; then
  got=$(sha256sum "$P" | cut -d" " -f1)
  [ "$got" = "$WANT" ] && echo "STEAM-PATCH-OK" || echo "STEAM-PATCH-SHA got=$got"
else
  echo "STEAM-PATCH-MISSING"
fi
# 2. waydroid-image x86_64 zips
W="$AUR/waydroid-image/upstream"
mkdir -p "$W"
PRE="https://sourceforge.net/projects/waydroid/files/images"
curl -sL --fail -o "$W/lineage-20.0.20261022_images_system-VANILLA-waydroid_x86_64-system.zip" "$PRE/system/lineage/waydroid_x86_64/lineage-20.0.20261022_images_system-VANILLA-waydroid_x86_64-system.zip" && echo DL-SYSTEM-DONE
curl -sL --fail -o "$W/lineage-20.0.20261022_images_vendor-MAINLINE-waydroid_x86_64-vendor.zip" "$PRE/vendor/waydroid_x86_64/lineage-20.0.20261022_images_vendor-MAINLINE-waydroid_x86_64-vendor.zip" && echo DL-VENDOR-DONE
sha256sum "$W"/*.zip
echo "want system 053552725bf4ae25e2d3f7e6f1947203294aa9d73dc17fe1f3abe646e5d3bd8a"
echo "want vendor 91663c337013145208b6c533d7e1fa2a915a9864ddc8fc56966f40cd759648ac"
echo "FIX-DONE"
