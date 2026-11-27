#!/bin/sh
# BayouOS install payload, stage 1: partition + pacstrap the target
# tree. Runs as root INSIDE the build VM booted from the BayouOS live
# ISO (M1 or later) with the blank target disk as /dev/vda.
#
# Produces a plain Arch tree at /mnt/target (no bootloader — GRUB is
# installed by Calamares at install time; no subvolumes — those are
# created at install time per spec §7.1).
set -u

TARGET_DISK=${TARGET_DISK:-/dev/vda}
PKG_LIST=${PKG_LIST:-/run/archiso/bootmnt/bayouos/x86_64/pkglist.x86_64.txt}
BEDROCK_SH=${BEDROCK_SH:-/usr/local/share/bayouos/bedrock/bedrock-linux-0.7.31-x86_64.sh}

fail() { echo "weave-stage1: $*" >&2; exit 1; }
[ -b "$TARGET_DISK" ] || fail "no block device $TARGET_DISK"

echo "partitioning $TARGET_DISK (GPT + single btrfs)..."
sgdisk --zap-all "$TARGET_DISK" || fail sgdisk-zap
sgdisk --new=1:0:0 --typecode=1:8300 --change-name=1:bayouos_root "$TARGET_DISK" \
  || fail sgdisk-new
partprobe "$TARGET_DISK" || true
sleep 2
ROOT_PART="${TARGET_DISK}1"

mkfs.btrfs -f -L bayouos_root "$ROOT_PART" || fail mkfs
mkdir -p /mnt/target
mount "$ROOT_PART" /mnt/target || fail mount

echo "pacstrap..."
grep -vE '^\s*(#|$)' "$PKG_LIST" | grep -oE '^[a-zA-Z0-9._+-]+' > /tmp/pkgs.txt \
  || fail "pkg list $PKG_LIST"
wc -l /tmp/pkgs.txt
pacstrap -c /mnt/target $(cat /tmp/pkgs.txt) || fail pacstrap

genfstab -U /mnt/target >> /mnt/target/etc/fstab || fail genfstab

# The stage-2 boot must come up with networking (brl fetch needs it),
# so enable NetworkManager in the target now. (The installed system
# gets its services from the Calamares services module instead.)
arch-chroot /mnt/target systemctl enable NetworkManager.service \
  || fail "enable NetworkManager"

echo "staging Bedrock assets in target /root..."
mkdir -p /mnt/target/root
cp /usr/local/share/bayouos/bedrock/hijack-and-fetch.sh /mnt/target/root/ \
  || fail "stage hijack script"
cp "$BEDROCK_SH" /mnt/target/root/ || fail "stage bedrock installer"
# Stage-2 driver: keep a copy on the disk if the operator fetched it
# (stage 2 otherwise fetches it over http from the host serve dir).
cp /root/weave-guest-stage2.sh /mnt/target/root/ 2>/dev/null || \
  echo "stage2 driver not pre-staged; stage 2 fetches it over http"

echo "WEAVE-STAGE1-DONE"
