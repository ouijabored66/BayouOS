#!/bin/sh
# BayouOS install step: merge the arch stratum's system users/groups
# into the target's skeleton /etc (passwd, group, shadow, gshadow).
# Runs in the LIVE environment (dontChroot: true), after every other
# etc-writing job, before chroot-cleanup.
#
# Why (bug #20, 2026-11-28): /etc/passwd and /etc/group are Bedrock
# [global] files, served from the skeleton etc. The skeleton copies
# are Bedrock's weave-time merge of the strata passwd files; package
# users created in the arch stratum AFTER that merge (sddm, polkitd,
# avahi, cups, flatpak, fwupd, ...) never appear in them. On the
# installed system the SDDM greeter then dies instantly:
#   getpwnam_r("sddm") username not found!
#   -> black login screen, sddm.service itself "active".
# Merge rule: any stratum entry whose NAME is missing from the
# skeleton file is appended verbatim (uid/gid preserved, matching
# the stratum's file ownership). Names already present keep the
# skeleton version.
set -u
ROOT=
if [ -n "${1:-}" ] && [ -d "$1/bedrock/strata/arch" ]; then
  ROOT=$1
else
  for d in /tmp/calamares-root-*; do
    [ -d "$d/bedrock/strata/arch" ] && ROOT=$d
  done
fi
[ -n "$ROOT" ] || { echo "passwdmerge: no Calamares target root found" >&2; exit 1; }
STRATUM=$ROOT/bedrock/strata/arch
merge_file() {
  src=$STRATUM/etc/$1
  dst=$ROOT/etc/$1
  [ -f "$src" ] && [ -f "$dst" ] || return 0
  cut -d: -f1 "$dst" > /tmp/.pm-have.$$
  while IFS= read -r line; do
    name=$(printf '%s' "$line" | cut -d: -f1)
    [ -n "$name" ] || continue
    grep -qx "$name" /tmp/.pm-have.$$ || printf '%s\n' "$line" >> "$dst"
  done < "$src"
  rm -f /tmp/.pm-have.$$
}
merge_file passwd
merge_file group
merge_file shadow
merge_file gshadow
grep -q '^sddm:' "$ROOT/etc/passwd" || { echo "passwdmerge: sddm STILL missing from target passwd" >&2; exit 1; }
grep -q '^sddm:' "$ROOT/etc/group" || { echo "passwdmerge: sddm group STILL missing" >&2; exit 1; }
echo "passwdmerge: stratum system users merged into target /etc"
