#!/bin/sh
# BayouOS install step: per-user unsnapshotted subvolumes (spec §7.1).
#   @games         -> /home/USER/Games
#   @home-cache    -> /home/USER/.cache
#   @waydroid-home -> /home/USER/.local/share/waydroid
# Runs chrooted in the target, AFTER the users module (account exists).
# Appends its own /etc/fstab lines. Username arrives as $1 from the
# Calamares ${USER} expansion in shellprocess-homesubvols.conf.
set -eu

fail() { echo "bayouos-homesubvols: $*" >&2; exit 1; }
USER_NAME=${1:?username required}

HOME_DIR="/home/$USER_NAME"
[ -d "$HOME_DIR" ] || fail "home dir $HOME_DIR missing (users step first)"

ROOTDEV=$(findmnt -no SOURCE / | sed 's/\[.*\]//') || fail "root device?"
UUID=$(blkid -s UUID -o value "$ROOTDEV") || fail "no UUID for $ROOTDEV"

mkdir -p /tmp/bayo-top
if ! findmnt /tmp/bayo-top >/dev/null 2>&1; then
  mount -o subvolid=0 "$ROOTDEV" /tmp/bayo-top || fail "top-level mount"
fi

mk_subvol() { # @subvol-name target-path
  case "$1" in @*) :;; *) fail "subvol name must start with @: $1";; esac
  if [ ! -e "/tmp/bayo-top/$1" ]; then
    btrfs subvolume create "/tmp/bayo-top/$1" || fail "create $1"
  fi
  mkdir -p "$2" || fail "mkdir $2"
  chown "$USER_NAME:" "$2" || fail "chown $2"
  grep -q "subvol=$1\\|subvol=/$1" /etc/fstab 2>/dev/null || \
    printf 'UUID=%s %s btrfs rw,noatime,compress=zstd:1,subvol=%s 0 0\n' \
      "$UUID" "$2" "$1" >> /etc/fstab
}

mk_subvol @games "$HOME_DIR/Games"
mk_subvol @home-cache "$HOME_DIR/.cache"
mk_subvol @waydroid-home "$HOME_DIR/.local/share/waydroid"

umount /tmp/bayo-top
echo "per-user subvolumes ready for $USER_NAME"
