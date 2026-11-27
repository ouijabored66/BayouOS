#!/bin/bash
# Vendor + pin the build-16 AUR packages into ~/bayouos/distro/aur/.
# For each package: download the AUR snapshot, hash it, parse the
# PKGBUILD for version + sources, download the upstream sources,
# and emit a PINNED line to ~/bayouos/vendor16-pinned.txt.
set -u
AUR=$HOME/bayouos/distro/aur
OUT=$HOME/bayouos/vendor16-pinned.txt
: > "$OUT"
PKGS="python-inputs python-steam hhd adjustor protonplus faugus-launcher heroic-games-launcher-bin protonup-qt hhd-ui waydroid-image"
for pkg in $PKGS; do
  echo "=== $pkg ==="
  d="$AUR/$pkg"
  mkdir -p "$d/upstream"
  if [ ! -f "$d/$pkg.tar.gz" ]; then
    curl -sL --fail -o "$d/$pkg.tar.gz" "https://aur.archlinux.org/cgit/aur.git/snapshot/$pkg.tar.gz" || { echo "FAIL snapshot $pkg"; continue; }
  fi
  snapsha=$(sha256sum "$d/$pkg.tar.gz" | cut -d" " -f1)
  work=$(mktemp -d)
  tar -xzf "$d/$pkg.tar.gz" -C "$work" || { echo "FAIL extract $pkg"; rm -rf "$work"; continue; }
  src="$work/$pkg"
  # Parse PKGBUILD in a subshell
  eval "$(cd "$src" && bash -c '
    source ./PKGBUILD 2>/dev/null
    echo "PKVER=$pkgver"; echo "PKREL=$pkgrel"
    printf "SRCS=%s\n" "${#source[@]}"
    for i in "${!source[@]}"; do echo "SRC_$i=${source[$i]}"; done
    for i in "${!sha256sums[@]}"; do echo "SHA_$i=${sha256sums[$i]}"; done
    printf "SHAS=%s\n" "${#sha256sums[@]}"
  ')"
  echo "version $PKVER-$PKREL, $SRCS sources"
  firstup=""
  for i in $(seq 0 $((SRCS-1))); do
    eval "s=\$SRC_$i"
    url="${s##*::}"
    case "$url" in
      http://*|https://*)
        base=$(basename "${url%%#*}")
        if [ ! -f "$d/upstream/$base" ]; then
          curl -sL --fail -o "$d/upstream/$base" "${url%%#*}" || { echo "FAIL upstream $pkg $base"; continue; }
        fi
        got=$(sha256sum "$d/upstream/$base" | cut -d" " -f1)
        eval "want=\$SHA_$i"
        if [ "$want" != "SKIP" ] && [ "$got" != "$want" ]; then
          echo "SHA MISMATCH $pkg $base got=$got want=$want"
        else
          echo "ok $base"
        fi
        [ -z "$firstup" ] && firstup=$got
        ;;
      git+*)
        echo "GIT SOURCE $pkg: $url (build will clone; no upstream file)"
        eval "gsha=\$SHA_$i"; [ -z "$firstup" ] && firstup=$gsha
        ;;
      *)
        echo "local source $pkg: $s (ships in snapshot)"
        ;;
    esac
  done
  echo "$pkg $PKVER-$PKREL $snapsha $firstup" >> "$OUT"
  rm -rf "$work"
done
echo "VENDOR16-DONE"
