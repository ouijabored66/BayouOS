#!/usr/bin/env bash
# Resolve an exact version from Cursor's signed amd64 index. The public key
# comes from the postinst of the previously pinned Grok Bot 1.10.0 package.
set -euo pipefail
version=$1
repo=https://downloads.cursor.com/aptrepo/dists/grok-bot
index=main/binary-amd64/Packages
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export GNUPGHOME=$tmp
gpg --batch --quiet --import "$(dirname "$0")/anysphere.asc"
curl -fsSL --proto '=https' --retry 3 "$repo/InRelease" -o "$tmp/InRelease"
gpg --batch --status-fd 1 --output "$tmp/Release" --decrypt "$tmp/InRelease" > "$tmp/status"
grep -qE '^\[GNUPG:\] VALIDSIG .*380FF4BCDC34A4BD92A3565342A1772E62E492D6( |$)' "$tmp/status"
digest=$(awk -v path="$index" '$3 == path && length($1) == 64 {print $1}' "$tmp/Release")
[[ $digest =~ ^[0-9a-f]{64}$ ]]
curl -fsSL --proto '=https' --retry 3 "$repo/$index" -o "$tmp/Packages"
printf '%s  %s\n' "$digest" "$tmp/Packages" | sha256sum --check --status
digest=$(awk -v version="$version" -v RS='' -F '\n' '
  {
    pkg = ver = arch = sum = ""
    for (i = 1; i <= NF; i++) {
      if ($i == "Package: grok-bot") pkg = 1
      if ($i == "Version: " version) ver = 1
      if ($i == "Architecture: amd64") arch = 1
      if ($i ~ /^SHA256: /) sum = substr($i, 9)
    }
    if (pkg && ver && arch) print sum
  }' "$tmp/Packages")
[[ $digest =~ ^[0-9a-f]{64}$ ]] || { echo "Missing or ambiguous Grok Bot $version checksum" >&2; exit 1; }
printf '%s\n' "$digest"
