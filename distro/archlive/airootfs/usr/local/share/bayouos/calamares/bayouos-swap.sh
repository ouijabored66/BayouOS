#!/bin/sh
# BayouOS install step: @swap subvolume + swapfile sized = RAM.
# Spec §7.1: swapfile on @swap (no compression, no CoW), sized equal
# to RAM. Runs chrooted in the target, after the fstab module.
set -eu

fail() { echo "bayouos-swap: $*" >&2; exit 1; }

ROOTDEV=$(findmnt -no SOURCE / | sed 's/\[.*\]//') || fail "root device?"
[ -n "$ROOTDEV" ] || fail "empty root device"
UUID=$(blkid -s UUID -o value "$ROOTDEV") || fail "no UUID for $ROOTDEV"

mkdir -p /tmp/bayo-top
if ! findmnt /tmp/bayo-top >/dev/null 2>&1; then
  mount -o subvolid=0 "$ROOTDEV" /tmp/bayo-top || fail "top-level mount"
fi
[ -e /tmp/bayo-top/@swap ] || btrfs subvolume create /tmp/bayo-top/@swap \
  || fail "create @swap"
umount /tmp/bayo-top

mkdir -p /swap
if ! findmnt /swap >/dev/null 2>&1; then
  mount -o subvol=@swap,noatime "$ROOTDEV" /swap || fail "mount /swap"
fi

MEMKB=$(awk '/^MemTotal:/{print $2}' /proc/meminfo) || fail "MemTotal?"
GIB=$(( (MEMKB + 1048575) / 1048576 ))
[ "$GIB" -ge 1 ] || fail "absurd RAM size: $GIB GiB"
echo "RAM detected: ${GIB} GiB -> swapfile ${GIB}g"

[ -e /swap/swapfile ] || btrfs filesystem mkswapfile --size "${GIB}g" /swap/swapfile \
  || fail "mkswapfile"
chmod 600 /swap/swapfile

grep -q '^UUID=.* /swap ' /etc/fstab 2>/dev/null || \
  printf 'UUID=%s /swap btrfs rw,noatime,subvol=@swap 0 0\n' "$UUID" >> /etc/fstab
grep -q '^/swap/swapfile ' /etc/fstab 2>/dev/null || \
  printf '/swap/swapfile none swap defaults 0 0\n' >> /etc/fstab

echo "swap ready: /swap/swapfile ${GIB}g on @swap"
