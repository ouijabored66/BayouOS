#!/bin/bash
# BayouOS ISO build: M1 method + M2 additions. HOST-SIDE.
# Run as the build USER (sudo is used only for mkarchiso itself;
# makepkg refuses root, so the AUR phase runs unprivileged).
#
#   1. distro/aur/build-aur.sh -> custompkgs/ + bayouos-local repo
#   2. requires the woven payload
#        archlive/airootfs/usr/local/share/bayouos/bayouos-root.sfs
#      (distro/bedrock/build-woven-root.sh; big, slow, cached)
#   3. stages a COPY of archlive, injects the [bayouos-local] stanza
#      (file:// absolute path — valid only on this host, hence a
#      staged copy, never committed), then runs mkarchiso exactly
#      the M1 way (mirrors + curl-resume hardening live in the
#      profile pacman.conf, official repos only).
#
# Usage: distro/build-iso.sh [workdir]
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "$0")/.." && pwd)
PROFILE=$REPO_ROOT/distro/archlive
WORK=${1:-$REPO_ROOT/distro/work-iso}
STAGE=$WORK/profile
OUT=$REPO_ROOT/distro/out

# 1. AUR packages (fails here if custompkgs is stale/missing).
bash "$REPO_ROOT/distro/aur/build-aur.sh"

# 2. Payload must exist.
PAYLOAD=$PROFILE/airootfs/usr/local/share/bayouos/bayouos-root.sfs
[ -f "$PAYLOAD" ] || {
  echo "missing payload: $PAYLOAD" >&2
  echo "run distro/bedrock/build-woven-root.sh first" >&2
  exit 1
}

# 3. Stage a build copy of the profile (custompkgs/ comes along via
# cp -a; it is gitignored and was built by step 1).
rm -rf "$STAGE"
cp -a "$PROFILE" "$STAGE"
cat >> "$STAGE/pacman.conf" <<EOF

[bayouos-local]
SigLevel = Optional TrustAll
Server = file://$STAGE/custompkgs
EOF

# 4. mkarchiso (needs root for pacstrap mounts).
sudo rm -rf "$WORK/mkarchiso"
sudo mkarchiso -v -w "$WORK/mkarchiso" -o "$OUT" "$STAGE"
ls -la "$OUT"
