#!/bin/bash
# Build pinned AUR packages at image time (host-side, run as a NON-root
# user with base-devel + pacman; makepkg refuses root).
#
# Reads distro/aur/PINNED. For each entry:
#   1. verifies the vendored AUR snapshot tarball hash,
#   2. extracts it, verifies PKGBUILD source sha256sums against the
#      vendored upstream tarballs in distro/aur/<name>/upstream/,
#   3. builds with makepkg -s (official-repo deps only),
#   4. drops the .pkg.tar.zst into distro/archlive/custompkgs/ and
#      (re)builds the bayouos-local repo database there.
#
# Usage: distro/aur/build-aur.sh   (run from the repo root)
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
AUR_DIR="$REPO_ROOT/distro/aur"
PKGDEST="$REPO_ROOT/distro/archlive/custompkgs"
PINNED="$AUR_DIR/PINNED"

mkdir -p "$PKGDEST"

# Official-repo build deps for everything in PINNED (calamares):
# extra-cmake-modules libglvnd ninja qt6-tools qt6-translations base-devel
# (checked host-side by makepkg -s; listed here so the failure is obvious).
while read -r pkg ver snapsha upsha; do
  case "$pkg" in \#*|"") continue;; esac
  echo "=== $pkg $ver ==="
  snap="$AUR_DIR/$pkg/$pkg.tar.gz"
  echo "$snapsha  $snap" | sha256sum -c -
  work=$(mktemp -d)
  tar -xzf "$snap" -C "$work"
  srcdir="$work/$pkg"
  # PKGBUILD pins the version and the upstream source checksum.
  actual=$(cd "$srcdir" && bash -c 'source ./PKGBUILD 2>/dev/null; echo $pkgver')
  [ "$actual" = "${ver%-*}" ] \
    || { echo "PKGBUILD pkgver mismatch for $pkg: got $actual want ${ver%-*}" >&2; exit 1; }
  if [ "$upsha" != "SKIP" ]; then grep -q "$upsha" "$srcdir/PKGBUILD" || { echo "PKGBUILD upstream checksum mismatch for $pkg" >&2; exit 1; }; fi
  # The upstream tarball itself is vendored; build offline from it.
  if [ -d "$AUR_DIR/$pkg/upstream" ]; then
    for t in "$AUR_DIR/$pkg"/upstream/*; do
      [ -f "$t" ] && cp "$t" "$srcdir/$(basename "$t")"
    done
  fi
  ( cd "$srcdir" && makepkg -s --noconfirm --needed )
  mv "$srcdir"/*.pkg.tar.zst "$PKGDEST/"
  rm -rf "$work"
done < "$PINNED"

( cd "$PKGDEST" && repo-add bayouos-local.db.tar.gz *.pkg.tar.zst )
echo "local repo ready: $PKGDEST"
