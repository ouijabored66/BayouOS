#!/bin/bash
# BayouOS M2 host payload build, v2: install the full profile package
# set into the proven M0 Bedrock disk's Arch stratum, using the build
# chroot's pacman with --root (pacstrap-style). The stratum chroot's
# bind-mount environment broke pacman's download temp-dir/space checks;
# the build chroot's pacman is the proven environment from host step 1.
set -u
W=/home/dylanr/bayouos/distro/work-woven
M=$W/mnt3
T=$M/bedrock/strata/arch
BUILD=/home/dylanr/bayouos/m0/root.x86_64
PKGFILE=/home/dylanr/bayouos/distro/work/iso/bayouos/pkglist.x86_64.txt

fail() { echo "PAYLOAD-FAIL: $*" >&2; exit 1; }

mountpoint -q "$M" || fail "payload disk not mounted at $M"
[ -d "$T/usr" ] || fail "arch stratum missing"
[ -d "$M/bedrock/strata/debian" ] || fail "debian stratum missing"

# Package list: builder's stage-1 filtering, plus the spec's kernels.
grep -vE '^\s*(#|$)' "$PKGFILE" | grep -oE '^[a-zA-Z0-9._+-]+' > "$W/pkgs.txt" \
  || fail "pkg list"
printf '%s\n' linux linux-zen linux-lts >> "$W/pkgs.txt"
sort -u "$W/pkgs.txt" -o "$W/pkgs.txt"
wc -l "$W/pkgs.txt"
cp "$W/pkgs.txt" "$BUILD/tmp/pkgs.txt" || fail "stage pkgs"

# Operation config: the stratum's own pacman.conf (multilib included),
# with the space check disabled (it misfires in this environment).
sed 's/^CheckSpace/#CheckSpace/' "$T/etc/pacman.conf" \
  > "$BUILD/tmp/pacman-payload.conf" || fail "config"

# Make the payload disk visible inside the build chroot.
mkdir -p "$BUILD/mnt/payload"
mount --bind "$M" "$BUILD/mnt/payload" || fail "bind payload"

cat > "$BUILD/tmp/payload2.sh" << 'INNER'
#!/bin/sh
set -x
P=/mnt/payload/bedrock/strata/arch
CFG=/tmp/pacman-payload.conf
pacman --root $P --config $CFG -Syu --noconfirm
echo "SYU-EXIT:$?"
pacman --root $P --config $CFG -S --needed --noconfirm $(cat /tmp/pkgs.txt)
echo "INSTALL-EXIT:$?"
pacman --root $P --config $CFG -Scc --noconfirm
echo "INNER-DONE"
INNER
chmod 755 "$BUILD/tmp/payload2.sh"

chroot "$BUILD" /tmp/payload2.sh
echo "CHROOT-EXIT:$?"

# Enable NetworkManager in the target (offline symlink operation).
mount --bind /proc "$T/proc" 2>/dev/null
chroot "$T" systemctl enable NetworkManager.service
echo "NM-EXIT:$?"
umount "$T/proc" 2>/dev/null

umount "$BUILD/mnt/payload"
echo "PAYLOAD-DONE"
