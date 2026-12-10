#!/usr/bin/env bash
# BayouOS 19.8 -> 19.8.1 ISO patcher (no VM needed).
#
# Usage (as root, x86_64 Debian or Arch host):
#   distro/patch-19.8.1/patch-iso.sh <orig.iso> <workdir> <outdir>
# Host tools: squashfs-tools xorriso libarchive-tools(bsdtar) zstd curl gpg
#             coreutils util-linux git (optional: cosign, shellcheck)
# Env:  FILES="a b ..."  override the list of distro/archlive/airootfs files
#                        copied into the live rootfs (paths relative to airootfs/)
#       GPG_KEY=<keyid>   re-sign airootfs.sfs (otherwise the .sig is dropped)
#       SKIP_FREE_CHECK=1 skip the 150 GB free-space check
#
# ---------------------------------------------------------------------------
# Provenance of every pin
#  * Input ISO bayouos-19.8.iso: sha256 below, 15,604,318,208 bytes, as
#    published in the 19.8 GitHub (split) release.
#  * 1Password signing key fingerprint 3FEF9748469ADBE15DA7CA80AC2D62742012EA22
#    from https://downloads.1password.com/linux/keys/1password.asc (also the
#    validpgpkeys in distro/aur/1password{,-cli}/PKGBUILD).
#  * 1password 8.12.48, 1password-cli 2.43.0, grok-bot 1.10.0: sha256 pins live
#    in the PKGBUILDs of this repo (distro/aur/*).
#  * Codex CLI 0.175.0: GitHub release openai/codex tag rust-v0.175.0, asset
#    codex-x86_64-unknown-linux-musl.tar.gz; sha256 recorded by hand;
#    sigstore bundle verified by hand (cosign, GitHub Actions OIDC identity).
#  * Claude Code 2.1.332 (stable): downloads.claude.ai manifest.json, signed
#    (manifest.json.sig) by key claude-code.asc, fingerprint
#    31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE; binary sha256 from that manifest.
#  * Antigravity CLI 1.5.27: sha512 from the official auto-updater manifest
#    https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests/linux_amd64.json
#    (no signature is offered upstream).
#  * Cursor CLI 2026.12.04-3564be9: URL + sha256 from the official
#    https://cursor.com/install script (no signature is offered upstream).
#  * Desktop apps cursor 3.33.38, antigravity-ide 2.10.0, antigravity 2.39.0:
#    sha256 pins in distro/aur/*/PKGBUILD (no vendor signature for these files).
#  * ChatGPT desktop (chatgpt-bin 26.1204.51411-1): OpenAI's Arch repo, as used
#    by https://persistent.oaistatic.com/codex-app-prod/linux/install-arch.sh;
#    package sha256 pinned + detached .sig verified against the repository key,
#    fingerprint 3BFA0E4AE8B8CC16A2D9BA684A3B4A566C4660E4.
#  * Claude desktop 18.57950.2: Anthropic's apt repo (Debian/Ubuntu only, so it
#    goes into the Debian stratum); key fingerprint
#    31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE, apt verifies Release.gpg ->
#    Packages -> .deb, and the .deb sha256 is pinned here as well.
# ---------------------------------------------------------------------------
set -euo pipefail
umask 022

ORIG_SHA256=3924420d7ff1ffae3e50f6b68f591bdd9e9d0b45bc13bd935d07140b0d2e07b4
ORIG_SIZE=15604318208
NEED_FREE_GB=150
NEW_VERSION=19.8.1
OUT_NAME=bayouos-${NEW_VERSION}.iso
PART_SIZE=1950000000

OP_KEY_URL=https://downloads.1password.com/linux/keys/1password.asc
OP_KEY_FPR=3FEF9748469ADBE15DA7CA80AC2D62742012EA22
EXP_1PASSWORD=8.12.48
EXP_OPCLI=2.43.0
EXP_GROKBOT=1.10.0
EXP_CURSOR=3.33.38
EXP_AGIDE=2.10.0
EXP_AGAPP=2.39.0

CHATGPT_VER=26.1204.51411-1
CHATGPT_BASE=https://persistent.oaistatic.com/codex-app-prod/linux/arch/26.1204.51411
CHATGPT_PKG=chatgpt-bin-${CHATGPT_VER}-x86_64.pkg.tar.zst
CHATGPT_URL=${CHATGPT_BASE}/x86_64/${CHATGPT_PKG}
CHATGPT_KEY_URL=${CHATGPT_BASE}/repository-signing-key.gpg
CHATGPT_SHA256=702faa3197ea45943d8d814efc8853d5128731a242d2fae3abe5c13fa8444e6e
CHATGPT_KEY_FPR=3BFA0E4AE8B8CC16A2D9BA684A3B4A566C4660E4

CLAUDE_DESKTOP_VER=18.57950.2
CLAUDE_DESKTOP_KEY_URL=https://downloads.claude.ai/claude-desktop/key.asc
CLAUDE_DESKTOP_KEY_FPR=31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE
CLAUDE_DESKTOP_SHA256=de426079f44620487d159b368d3129ebd6bd88d9756ef9dceb4104896dbbb8f4
CLAUDE_DESKTOP_LIST='deb [arch=amd64,arm64 signed-by=/usr/share/keyrings/claude-desktop-archive-keyring.asc] https://downloads.claude.ai/claude-desktop/apt/stable stable main'

CODEX_VER=0.175.0
CODEX_URL=https://github.com/openai/codex/releases/download/rust-v${CODEX_VER}/codex-x86_64-unknown-linux-musl.tar.gz
CODEX_SIGSTORE_URL=https://github.com/openai/codex/releases/download/rust-v${CODEX_VER}/codex-x86_64-unknown-linux-musl.sigstore
CODEX_SHA256=9ed2110b4f0a2792faa7ee5a6bec2c56c14204470affbdef0f03c4c184299c42

CLAUDE_VER=2.1.332
CLAUDE_BASE=https://downloads.claude.ai/claude-code-releases/${CLAUDE_VER}
CLAUDE_URL=${CLAUDE_BASE}/linux-x64/claude
CLAUDE_SHA256=a2df1f41bb00250992926420d0063f89b127cb81abdd284dbefb80c50ff1d026
CLAUDE_KEY_URL=https://downloads.claude.ai/keys/claude-code.asc
CLAUDE_KEY_FPR=31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE

AGY_VER=1.5.27
AGY_URL=https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.27-6126849739325440/linux-x64/cli_linux_x64.tar.gz
AGY_SHA512=10e4b681c388e020d56f25e07c1838d5dee2a23a57b2cd36bc354c02a58d212b6cbc3b0b7e713c8acd697ac1e74317abbd60aeebb6351ae21c3a158c7ecef8be

CURSOR_VER=2026.12.04-3564be9
CURSOR_URL=https://downloads.cursor.com/lab/${CURSOR_VER}/linux/x64/agent-cli-package.tar.gz
CURSOR_SHA256=49a6a2d2c1aa87ad1156d1e639bdefc679c698e90191f7ef591803824063bc68

SETUID_4755=(su sudo passwd mount umount newgrp chsh chfn gpasswd pkexec fusermount3 newuidmap newgidmap)

# ---------------------------------------------------------------- helpers
step() { printf '\n===== [patch-19.8.1] STEP %s =====\n' "$*"; }
log()  { printf '[patch-19.8.1] %s\n' "$*"; }
die()  { printf '[patch-19.8.1] FATAL: %s\n' "$*" >&2; exit 1; }

[[ $# -eq 3 ]] || die "usage: $0 <orig.iso> <workdir> <outdir>"
[[ $EUID -eq 0 ]] || die "must run as root"
[[ $(uname -m) == x86_64 ]] || die "x86_64 host required"

SCRIPT_DIR=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
REPO=$(cd "$SCRIPT_DIR/../.." && pwd)
ORIG_ISO=$(readlink -f "$1")
mkdir -p "$2" "$3"
WORK=$(readlink -f "$2")
OUT=$(readlink -f "$3")

for t in unsquashfs mksquashfs xorriso bsdtar zstd curl gpg sha256sum sha512sum split mount umount chroot timeout; do
  command -v "$t" >/dev/null || die "missing host tool: $t"
done

T=$WORK/iso-tree        # extracted ISO
L=$WORK/live            # live rootfs (airootfs.sfs)
P=$WORK/payload         # install payload (bayouos-root.sfs)
A=$P/bedrock/strata/arch
D=$P/bedrock/strata/debian
MUSE_LIST=$WORK/muse-removed.txt
DL=$WORK/dl
MNT=$WORK/mnt
REPORT=$OUT/pacman-Qkk-report.txt
CHROOT_MOUNTS=()
RESOLV_BACKUP=""
D_RESOLV_BACKUP=""

cleanup() {
  local rc=$?
  set +e
  for ((i=${#CHROOT_MOUNTS[@]}-1; i>=0; i--)); do
    umount -R "${CHROOT_MOUNTS[i]}" 2>/dev/null || umount -l "${CHROOT_MOUNTS[i]}" 2>/dev/null
  done
  CHROOT_MOUNTS=()
  for m in "$MNT/payload" "$MNT/live" "$MNT/iso"; do
    mountpoint -q "$m" 2>/dev/null && umount "$m"
  done
  restore_resolv
  restore_d_policy
  restore_d_resolv
  [[ $rc -ne 0 ]] && log "aborted with exit code $rc (workdir kept: $WORK)"
  exit $rc
}
trap cleanup EXIT INT TERM

restore_resolv() {
  [[ -n $RESOLV_BACKUP ]] || return 0
  rm -f "$A/etc/resolv.conf"
  if [[ $RESOLV_BACKUP == "<symlink>"* ]]; then
    ln -s "${RESOLV_BACKUP#<symlink>}" "$A/etc/resolv.conf"
  elif [[ $RESOLV_BACKUP != "<none>" ]]; then
    mv "$RESOLV_BACKUP" "$A/etc/resolv.conf"
  fi
  RESOLV_BACKUP=""
}

chroot_up() {
  local d
  for d in dev proc sys run; do
    mkdir -p "$A/$d"
    mount --rbind "/$d" "$A/$d"
    mount --make-rslave "$A/$d"
    CHROOT_MOUNTS+=("$A/$d")
  done
  if [[ -L $A/etc/resolv.conf ]]; then
    RESOLV_BACKUP="<symlink>$(readlink "$A/etc/resolv.conf")"
  elif [[ -e $A/etc/resolv.conf ]]; then
    RESOLV_BACKUP=$WORK/resolv.conf.orig; cp -a "$A/etc/resolv.conf" "$RESOLV_BACKUP"
  else
    RESOLV_BACKUP="<none>"
  fi
  rm -f "$A/etc/resolv.conf"
  cp -L /etc/resolv.conf "$A/etc/resolv.conf"
}

chroot_down() {
  local i
  for ((i=${#CHROOT_MOUNTS[@]}-1; i>=0; i--)); do
    umount -R "${CHROOT_MOUNTS[i]}"
  done
  CHROOT_MOUNTS=()
  restore_resolv
}

# run a command inside the Arch stratum with a clean environment
inarch() { chroot "$A" /usr/bin/env -i PATH=/usr/bin:/usr/sbin HOME=/root LANG=C.UTF-8 "$@"; }

# ---- Debian stratum chroot (Claude desktop)
D_POLICY_BACKUP=""
restore_d_policy() {
  [[ -n $D_POLICY_BACKUP ]] || return 0
  rm -f "$D/usr/sbin/policy-rc.d"
  if [[ $D_POLICY_BACKUP != "<none>" ]]; then mv "$D_POLICY_BACKUP" "$D/usr/sbin/policy-rc.d"; fi
  D_POLICY_BACKUP=""
}
restore_d_resolv() {
  [[ -n $D_RESOLV_BACKUP ]] || return 0
  rm -f "$D/etc/resolv.conf"
  if [[ $D_RESOLV_BACKUP == "<symlink>"* ]]; then
    ln -s "${D_RESOLV_BACKUP#<symlink>}" "$D/etc/resolv.conf"
  elif [[ $D_RESOLV_BACKUP != "<none>" ]]; then
    mv "$D_RESOLV_BACKUP" "$D/etc/resolv.conf"
  fi
  D_RESOLV_BACKUP=""
}
deb_up() {
  local d
  for d in dev proc sys run; do
    mkdir -p "$D/$d"
    mount --rbind "/$d" "$D/$d"
    mount --make-rslave "$D/$d"
    CHROOT_MOUNTS+=("$D/$d")
  done
  if [[ -L $D/etc/resolv.conf ]]; then
    D_RESOLV_BACKUP="<symlink>$(readlink "$D/etc/resolv.conf")"
  elif [[ -e $D/etc/resolv.conf ]]; then
    D_RESOLV_BACKUP=$WORK/resolv.conf.debian.orig; cp -a "$D/etc/resolv.conf" "$D_RESOLV_BACKUP"
  else
    D_RESOLV_BACKUP="<none>"
  fi
  rm -f "$D/etc/resolv.conf"
  cp -L /etc/resolv.conf "$D/etc/resolv.conf"
  if [[ -e $D/usr/sbin/policy-rc.d || -L $D/usr/sbin/policy-rc.d ]]; then
    D_POLICY_BACKUP=$WORK/policy-rc.d.orig; mv "$D/usr/sbin/policy-rc.d" "$D_POLICY_BACKUP"
  else
    D_POLICY_BACKUP="<none>"
  fi
  printf '#!/bin/sh\nexit 101\n' > "$D/usr/sbin/policy-rc.d"; chmod 755 "$D/usr/sbin/policy-rc.d"
}
deb_down() {
  chroot_down          # unmounts every CHROOT_MOUNTS entry (none of A's are left at this point)
  restore_d_policy
  restore_d_resolv
}
indeb() { chroot "$D" /usr/bin/env -i PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
          HOME=/root LANG=C.UTF-8 DEBIAN_FRONTEND=noninteractive "$@"; }

# ---- Muse removal (owner-approved). Exact name patterns only:
# ^muse$ or ^muse[-_.] (case-insensitive), muse*.service/.timer units whose
# name is muse or muse[-_.@]..., and .desktop files whose Exec= has the word
# 'muse' or whose Name= is exactly Muse. Never 'museum', 'gst-plugins', ...
is_muse_name() { local n=${1,,}; [[ $n =~ ^\.?muse($|[-_.]) ]]; }
is_muse_desktop() { # file
  [[ -f $1 ]] || return 1
  grep -i '^Exec=' "$1" 2>/dev/null | grep -qiw muse && return 0
  grep -qixE 'Name=Muse' "$1" 2>/dev/null
}
# only follow dirs that resolve inside the root (absolute symlinks in an
# unpacked tree would otherwise point at the host)
in_root() { # root path
  local r p
  r=$(readlink -f "$1") || return 1
  [[ -d $2 ]] || return 1
  p=$(readlink -f "$2") || return 1
  [[ $p == "$r" || $p == "$r"/* ]]
}
MUSE_NAME_DIRS=(usr/bin usr/local/bin opt etc/skel/.local/bin etc/skel/.local/share/applications
  etc/skel/Desktop etc/skel/.config/autostart etc/xdg/autostart usr/share/applications
  usr/local/share/applications etc/skel/.config etc/skel)
MUSE_UNIT_DIRS=(etc/systemd/system usr/lib/systemd/system usr/lib/systemd/user etc/systemd/user
  etc/skel/.config/systemd/user)
MUSE_ICON_DIRS=(usr/share/icons usr/share/pixmaps)
MUSE_HOME_SUB=(.local/bin .local/share/applications Desktop .config/autostart .config .config/systemd/user)
# muse_scan <mode rm|list> <root...>: prints every matching path; removes it in rm mode
muse_scan() {
  local mode=$1; shift
  local R dir f h dirs
  for R in "$@"; do
    [[ -d $R ]] || continue
    dirs=("${MUSE_NAME_DIRS[@]}")
    for h in "$R"/home/*/; do
      [[ -d $h ]] || continue
      h=${h%/}; h=${h#"$R"/}
      dirs+=("$h")
      for f in "${MUSE_HOME_SUB[@]}"; do dirs+=("$h/$f"); done
    done
    for dir in "${dirs[@]}"; do
      in_root "$R" "$R/$dir" || continue
      for f in "$R/$dir"/* "$R/$dir"/.[!.]*; do
        [[ -e $f || -L $f ]] || continue
        if is_muse_name "$(basename "$f")" || { [[ $f == *.desktop ]] && is_muse_desktop "$f"; }; then
          echo "$f"
          if [[ $mode == rm ]]; then rm -rf "$f"; fi
        fi
      done
    done
    for dir in "${MUSE_UNIT_DIRS[@]}"; do
      in_root "$R" "$R/$dir" || continue
      find "$R/$dir" -maxdepth 2 \( -type f -o -type l \) -regextype posix-extended \
        -iregex '.*/muse([-_.@][^/]*)?\.(service|timer)' -print | while read -r f; do
          echo "$f"; if [[ $mode == rm ]]; then rm -f "$f"; fi; done
    done
    for dir in "${MUSE_ICON_DIRS[@]}"; do
      in_root "$R" "$R/$dir" || continue
      find "$R/$dir" \( -type f -o -type l \) -iname 'muse.*' -print | while read -r f; do
          echo "$f"; if [[ $mode == rm ]]; then rm -f "$f"; fi; done
    done
  done
  return 0
}

# no logins/app state baked in: <root...>
NOLOGIN_PATTERNS=(.cursor .config/Cursor .antigravity '.config/Antigravity*' .config/ChatGPT .config/Claude)
nologin_scan() {
  local R base p m
  for R in "$@"; do
    for base in root etc/skel; do
      for p in "${NOLOGIN_PATTERNS[@]}"; do
        for m in "$R/$base"/$p; do
          if [[ -e $m || -L $m ]]; then echo "$m"; fi
        done
      done
    done
  done
  return 0
}

# read "Compression X / Block size N / compression-level L" from unsquashfs -s
sqfs_opts() {
  local info comp bs lvl
  info=$(unsquashfs -s "$1")
  comp=$(awk '/^Compression /{print $2; exit}' <<<"$info")
  bs=$(awk '/^Block size /{print $3; exit}' <<<"$info")
  lvl=$(grep -oiE 'compression-level[ :]*[0-9]+' <<<"$info" | grep -oE '[0-9]+$' | head -n1 || true)
  [[ -n $comp && -n $bs ]] || die "cannot read squashfs params of $1"
  local opts="-comp $comp -b $bs"
  [[ -n $lvl && $comp == zstd ]] && opts+=" -Xcompression-level $lvl"
  echo "$opts"
}

fetch() { # url dest
  [[ -s $2 ]] && return 0   # cached in workdir/dl; caller always re-verifies
  curl -fL --proto '=https' --tlsv1.2 --retry 3 -o "$2.part" "$1" || die "download failed: $1"
  mv "$2.part" "$2"
}

check_sum() { # algo expected file
  local got; got=$("$1sum" "$3" | awk '{print $1}')
  [[ $got == "$2" ]] || die "$1 mismatch for $3: got $got want $2"
  log "$1 OK: $(basename "$3")"
}

set_mode_if() { # mode owner path  (only if it exists as a real file)
  local f=$3
  [[ -f $f && ! -L $f ]] || return 0
  chown "$2" "$f"; chmod "$1" "$f"
  log "set $1 $2 on ${f#"$WORK"/}"
}

# ================================================================ STEP 1
step "1 verify input ISO and free space"
[[ -f $ORIG_ISO ]] || die "no such ISO: $ORIG_ISO"
size=$(stat -c %s "$ORIG_ISO")
[[ $size -eq $ORIG_SIZE ]] || die "size $size != $ORIG_SIZE"
check_sha256() { local got; got=$(sha256sum "$ORIG_ISO" | awk '{print $1}'); [[ $got == "$ORIG_SHA256" ]] || die "ISO sha256 $got != $ORIG_SHA256"; }
check_sha256; log "input ISO sha256 OK"
free_gb=$(( $(df -P -B1G "$WORK" | awk 'NR==2{print $4}') ))
log "free space in workdir: ${free_gb} GB (need ${NEED_FREE_GB})"
if [[ ${SKIP_FREE_CHECK:-0} != 1 && $free_gb -lt $NEED_FREE_GB ]]; then
  die "not enough free space in $WORK"
fi
[[ ! -e $T && ! -e $L && ! -e $P ]] || die "workdir not clean (iso-tree/live/payload exist); use a fresh workdir"
mkdir -p "$DL" "$MNT"/{iso,live,payload}

# ================================================================ STEP 2
step "2 extract ISO tree and record boot options"
xorriso -indev "$ORIG_ISO" -report_el_torito as_mkisofs > "$WORK/boot-opts.txt"
xorriso -indev "$ORIG_ISO" -report_el_torito plain > "$WORK/boot-orig-plain.txt" 2>&1
VOLID=$(xorriso -indev "$ORIG_ISO" -pvd_info 2>/dev/null | sed -n "s/^Volume Id *: *//p" | head -n1)
[[ -n $VOLID ]] || die "could not read volume id"
log "volume id: $VOLID"
echo "$VOLID" > "$WORK/volid.txt"
mkdir -p "$T"
xorriso -osirrox on -indev "$ORIG_ISO" -extract / "$T"
chmod -R u+w "$T"

# ================================================================ STEP 3
step "3 locate and unpack squashfs images"
SFS=$(find "$T" -type f -name airootfs.sfs | head -n1)
[[ -n $SFS ]] || die "airootfs.sfs not found in ISO tree"
SFS_DIR=$(dirname "$SFS")
log "airootfs: ${SFS#"$T"}"
LIVE_OPTS=$(sqfs_opts "$SFS"); log "live squashfs options: $LIVE_OPTS"
unsquashfs -d "$L" -xattrs "$SFS"
PAYLOAD_SFS=$L/usr/local/share/bayouos/bayouos-root.sfs
[[ -f $PAYLOAD_SFS ]] || die "payload $PAYLOAD_SFS missing"
PAYLOAD_OPTS=$(sqfs_opts "$PAYLOAD_SFS"); log "payload squashfs options: $PAYLOAD_OPTS"
unsquashfs -d "$P" -xattrs "$PAYLOAD_SFS"
rm -f "$PAYLOAD_SFS"   # rebuilt in step 6; frees space
[[ -d $A/var/lib/pacman/local ]] || die "Arch stratum not found at $A"
printf 'LIVE_OPTS=%s\nPAYLOAD_OPTS=%s\n' "$LIVE_OPTS" "$PAYLOAD_OPTS" > "$WORK/sqfs-opts.txt"

# ================================================================ STEP 4
step "4c remove Bitwarden"
chroot_up
for pkg in bitwarden bitwarden-cli; do
  if inarch pacman -Q "$pkg" >/dev/null 2>&1; then
    inarch pacman -Rns --noconfirm "$pkg"; log "removed package $pkg"
  else
    log "package $pkg not installed"
  fi
done
if [[ -x $A/usr/bin/flatpak ]] && inarch flatpak info --system com.bitwarden.desktop >/dev/null 2>&1; then
  inarch flatpak uninstall --system -y --noninteractive com.bitwarden.desktop
  log "removed flatpak com.bitwarden.desktop"
fi
for R in "$P" "$A"; do
  for f in usr/bin/bw usr/bin/bitwarden-desktop opt/Bitwarden; do
    [[ -e $R/$f || -L $R/$f ]] && { rm -rf "${R:?}/$f"; log "deleted ${R#"$WORK"/}/$f"; }
  done
  shopt -s nullglob nocaseglob
  for f in "$R"/usr/share/applications/bitwarden*.desktop "$R"/usr/share/applications/com.bitwarden*.desktop \
           "$R"/etc/skel/Desktop/*bitwarden*.desktop "$R"/etc/skel/.local/share/applications/*bitwarden*.desktop \
           "$R"/home/*/Desktop/*bitwarden*.desktop; do
    rm -f "$f"; log "deleted ${f#"$WORK"/}"
  done
  shopt -u nullglob nocaseglob
done

step "4d build and install 1password, 1password-cli, grok-bot, cursor, antigravity-ide, antigravity"
LOCAL_PKGS=(1password-cli 1password grok-bot cursor antigravity-ide antigravity)
inarch pacman -S --needed --noconfirm base-devel sudo
# system uid (<1000) so the 1password PKGBUILD does not list it in POLICY_OWNERS
inarch id bayoubuild >/dev/null 2>&1 && die "user bayoubuild already exists in the stratum"
inarch useradd -r -m -d /tmp/build/home -s /bin/bash bayoubuild
# temporary: lets makepkg -s install deps via pacman (removed in step 4g)
echo 'bayoubuild ALL=(root) NOPASSWD: /usr/bin/pacman' > "$A/etc/sudoers.d/99-bayoubuild"
chmod 440 "$A/etc/sudoers.d/99-bayoubuild"
rm -rf "$A/tmp/build/pkgs"; mkdir -p "$A/tmp/build"
for d in "${LOCAL_PKGS[@]}"; do
  [[ -f $REPO/distro/aur/$d/PKGBUILD ]] || die "missing $REPO/distro/aur/$d"
  cp -a "$REPO/distro/aur/$d" "$A/tmp/build/$d"
done
fetch "$OP_KEY_URL" "$DL/1password.asc"
cp "$DL/1password.asc" "$A/tmp/build/1password.asc"
inarch chown -R bayoubuild: /tmp/build
asbuild() { chroot "$A" /usr/bin/env -i PATH=/usr/bin:/usr/sbin HOME=/tmp/build/home LANG=C.UTF-8 \
            /usr/bin/setpriv --reuid=bayoubuild --regid=bayoubuild --init-groups "$@"; }
asbuild gpg --batch --import /tmp/build/1password.asc
asbuild gpg --batch --with-colons --fingerprint | grep -q "^fpr:::::::::${OP_KEY_FPR}:" \
  || die "1Password key fingerprint mismatch"
log "1Password signing key fingerprint OK: $OP_KEY_FPR"
BUILT=()
for d in "${LOCAL_PKGS[@]}"; do
  log "makepkg $d"
  chroot "$A" /usr/bin/env -i PATH=/usr/bin:/usr/sbin HOME=/tmp/build/home LANG=C.UTF-8 \
    /bin/sh -c "cd /tmp/build/$d && PKGDEST=/tmp/build/out exec setpriv --reuid=bayoubuild --regid=bayoubuild --init-groups makepkg -s --noconfirm --cleanbuild" \
    || die "makepkg failed for $d"
done
shopt -s nullglob
for f in "$A"/tmp/build/out/*.pkg.tar.*; do [[ $f == *.sig ]] || BUILT+=("/tmp/build/out/$(basename "$f")"); done
shopt -u nullglob
[[ ${#BUILT[@]} -ge ${#LOCAL_PKGS[@]} ]] || die "expected ${#LOCAL_PKGS[@]} built packages, got ${#BUILT[@]}"
inarch pacman -U --noconfirm "${BUILT[@]}"
while read -r name want; do
  got=$(inarch pacman -Q "$name" | awk '{print $2}')
  [[ ${got%-*} == "$want" ]] || die "$name version $got != $want"
  log "installed $name $got"
done <<<"1password $EXP_1PASSWORD
1password-cli $EXP_OPCLI
grok-bot $EXP_GROKBOT
cursor $EXP_CURSOR
antigravity-ide $EXP_AGIDE
antigravity $EXP_AGAPP"
POL=$A/usr/share/polkit-1/actions/com.1password.1Password.policy
if [[ -f $POL ]]; then
  if grep -q bayoubuild "$POL" || grep -qE '<annotate key="org.freedesktop.policykit.owner">[[:space:]]*</annotate>' "$POL"; then
    sed -i -E 's#(<annotate key="org.freedesktop.policykit.owner">)[^<]*(</annotate>)#\1unix-group:wheel\2#' "$POL"
    log "rewrote 1Password polkit owners to unix-group:wheel"
  fi
  grep -q bayoubuild "$POL" && die "polkit policy still lists bayoubuild"
fi

step "4a pacman -Qkk report and setuid repair"
inarch pacman -Qkk 2>&1 | grep -iE "permission|mode|owner" > "$REPORT" || true
log "pacman -Qkk mode/owner report: $(wc -l < "$REPORT") lines -> $REPORT"
DBUS_GID=$(awk -F: '$1=="dbus"{print $3}' "$A/etc/group")
for R in "$A" "$P"; do
  [[ $R == "$P" && -L $P/usr ]] && continue
  set_mode_if 4755 0:0 "$R/usr/bin/unix_chkpwd"
  set_mode_if 4755 0:0 "$R/usr/sbin/unix_chkpwd"
  for b in "${SETUID_4755[@]}"; do
    for dir in usr/bin usr/sbin; do
      f=$R/$dir/$b
      [[ -f $f && ! -L $f ]] || continue
      [[ -u $f ]] || set_mode_if 4755 0:0 "$f"
    done
  done
  set_mode_if 4755 0:0 "$R/usr/lib/polkit-1/polkit-agent-helper-1"
  if [[ -n $DBUS_GID ]]; then
    set_mode_if 4750 "0:$DBUS_GID" "$R/usr/lib/dbus-daemon-launch-helper"
  fi
done

step "4e AI coding CLIs (system-wide, no config)"
command -v cosign >/dev/null && fetch "$CODEX_SIGSTORE_URL" "$DL/codex.sigstore"
fetch "$CODEX_URL"   "$DL/codex.tar.gz";  check_sum sha256 "$CODEX_SHA256" "$DL/codex.tar.gz"
fetch "$CLAUDE_URL"  "$DL/claude";        check_sum sha256 "$CLAUDE_SHA256" "$DL/claude"
fetch "$CLAUDE_BASE/manifest.json"     "$DL/claude-manifest.json"
fetch "$CLAUDE_BASE/manifest.json.sig" "$DL/claude-manifest.json.sig"
fetch "$CLAUDE_KEY_URL" "$DL/claude-code.asc"
fetch "$AGY_URL"     "$DL/agy.tar.gz";    check_sum sha512 "$AGY_SHA512" "$DL/agy.tar.gz"
fetch "$CURSOR_URL"  "$DL/cursor.tar.gz"; check_sum sha256 "$CURSOR_SHA256" "$DL/cursor.tar.gz"

# Claude: verify signed manifest, then binary checksum against it
GH=$(mktemp -d "$WORK/gnupg.XXXXXX"); chmod 700 "$GH"
gpg --homedir "$GH" --batch --quiet --import "$DL/claude-code.asc"
gpg --homedir "$GH" --batch --with-colons --fingerprint | grep -q "^fpr:::::::::${CLAUDE_KEY_FPR}:" \
  || die "Claude Code key fingerprint mismatch"
gpg --homedir "$GH" --batch --status-fd 1 --verify "$DL/claude-manifest.json.sig" "$DL/claude-manifest.json" 2>/dev/null \
  | grep -q "^\[GNUPG:\] VALIDSIG ${CLAUDE_KEY_FPR} " || die "Claude manifest signature invalid"
rm -rf "$GH"
MANI_SUM=$(tr -d ' \n\t' < "$DL/claude-manifest.json" | grep -oE '"linux-x64":\{[^}]*\}' | grep -oE '"checksum":"[0-9a-f]{64}"' | grep -oE '[0-9a-f]{64}')
[[ $MANI_SUM == "$CLAUDE_SHA256" ]] || die "Claude manifest checksum ($MANI_SUM) != pin"
log "Claude Code manifest signature + checksum OK"

X=$WORK/ai-extract; rm -rf "$X"; mkdir -p "$X"/{codex,agy,cursor}
bsdtar -xf "$DL/codex.tar.gz"  -C "$X/codex"
bsdtar -xf "$DL/agy.tar.gz"    -C "$X/agy"
bsdtar -xf "$DL/cursor.tar.gz" -C "$X/cursor"
CODEX_BIN=$(find "$X/codex" -type f -name 'codex*' | head -n1); [[ -n $CODEX_BIN ]] || die "codex binary not in tarball"
if command -v cosign >/dev/null; then
  cosign verify-blob --bundle "$DL/codex.sigstore" \
    --certificate-identity-regexp '^https://github.com/openai/codex/' \
    --certificate-oidc-issuer https://token.actions.githubusercontent.com "$CODEX_BIN" \
    || die "codex sigstore verification failed"
  log "codex sigstore OK"
else
  log "cosign not on PATH: codex sigstore check skipped (sha256 pin still enforced)"
fi
[[ -f $X/agy/antigravity ]] || die "antigravity binary not in tarball"
[[ -d $X/cursor/dist-package ]] || die "cursor tarball lacks dist-package/"

AI=$A/opt/ai-cli
rm -rf "$AI"; install -d -m 755 "$AI"/{codex,claude,antigravity}
install -m 755 "$CODEX_BIN" "$AI/codex/codex"
install -m 755 "$DL/claude" "$AI/claude/claude"
install -m 755 "$X/agy/antigravity" "$AI/antigravity/antigravity"
cp -a "$X/cursor/dist-package" "$AI/cursor-agent"
chown -R 0:0 "$AI"
find "$AI" -type d -exec chmod 755 {} +
chmod -R go-w "$AI"
rm -rf "$X"
link_bins() { # rootdir
  install -d -m 755 "$1/usr/local/bin"
  ln -sfn /opt/ai-cli/codex/codex                "$1/usr/local/bin/codex"
  ln -sfn /opt/ai-cli/claude/claude              "$1/usr/local/bin/claude"
  ln -sfn /opt/ai-cli/antigravity/antigravity    "$1/usr/local/bin/agy"
  ln -sfn /opt/ai-cli/antigravity/antigravity    "$1/usr/local/bin/antigravity"
  ln -sfn /opt/ai-cli/cursor-agent/cursor-agent  "$1/usr/local/bin/cursor-agent"
  ln -sfn /opt/ai-cli/cursor-agent/cursor-agent  "$1/usr/local/bin/agent"
}
link_bins "$A"
if [[ -d $P/usr/local/bin && ! -L $P/usr/local/bin && ! -L $P/usr/local && \
      $(stat -c %i "$P/usr/local/bin") != $(stat -c %i "$A/usr/local/bin") ]]; then
  link_bins "$P"; log "also linked AI CLIs in payload /usr/local/bin"
fi
cat > "$A/etc/profile.d/bayouos-ai-cli.sh" <<'EOF'
# BayouOS 19.8.1: system-wide AI coding CLIs live in /opt/ai-cli and are
# linked from /usr/local/bin.
case ":$PATH:" in *:/usr/local/bin:*) ;; *) PATH="/usr/local/bin:$PATH"; export PATH ;; esac
# Claude Code is installed root-owned for all users and cannot update itself;
# updates ship with BayouOS. This only disables its self-updater.
export DISABLE_AUTOUPDATER=1
EOF
chown 0:0 "$A/etc/profile.d/bayouos-ai-cli.sh"; chmod 644 "$A/etc/profile.d/bayouos-ai-cli.sh"

log "verifying AI CLI versions in the chroot"
snap_root() { find "$A/root" -mindepth 1 -maxdepth 3 2>/dev/null | sort; }
before=$(snap_root)
mkdir -p "$A/tmp/verifyhome"
vcheck() { # expected cmd...
  local exp=$1; shift
  local out
  out=$(timeout 60 chroot "$A" /usr/bin/env -i PATH=/usr/local/bin:/usr/bin:/usr/sbin HOME=/tmp/verifyhome \
        DISABLE_AUTOUPDATER=1 TERM=dumb "$@" </dev/null 2>&1) || die "'$*' failed: $out"
  grep -qF -- "$exp" <<<"$out" || die "'$*' printed '$out', expected $exp"
  log "$* -> $(head -n1 <<<"$out")"
}
vcheck "$CODEX_VER"  codex --version
vcheck "$CLAUDE_VER" claude --version
vcheck "$AGY_VER"    agy --version
vcheck "$CURSOR_VER" cursor-agent --version
rm -rf "$A/tmp/verifyhome"
after=$(snap_root)
[[ $before == "$after" ]] || die "AI CLI verification created files under /root"
for d in .codex .claude .claude.json .gemini .antigravity .cursor .config/cursor .config/claude .local/share/cursor-agent; do
  [[ ! -e $A/root/$d ]] || die "unexpected $A/root/$d"
done
for R in "$A" "$P"; do
  for d in .codex .claude .gemini .antigravity .cursor; do
    [[ ! -e $R/etc/skel/$d ]] || die "unexpected $R/etc/skel/$d"
  done
done

step "4h ChatGPT desktop (OpenAI Arch repo, chatgpt-bin $CHATGPT_VER)"
fetch "$CHATGPT_URL"      "$DL/$CHATGPT_PKG"
fetch "$CHATGPT_URL.sig"  "$DL/$CHATGPT_PKG.sig"
fetch "$CHATGPT_KEY_URL"  "$DL/openai-repository-signing-key.gpg"
check_sum sha256 "$CHATGPT_SHA256" "$DL/$CHATGPT_PKG"
fprs=$(gpg --batch --show-keys --with-colons "$DL/openai-repository-signing-key.gpg" | awk -F: '$1=="fpr"{print $10}')
grep -qxF "$CHATGPT_KEY_FPR" <<<"$fprs" || die "OpenAI repository key fingerprint mismatch (got: $fprs)"
GH=$(mktemp -d "$WORK/gnupg.XXXXXX"); chmod 700 "$GH"
gpg --homedir "$GH" --batch --quiet --import "$DL/openai-repository-signing-key.gpg"
gpg --homedir "$GH" --batch --status-fd 1 --verify "$DL/$CHATGPT_PKG.sig" "$DL/$CHATGPT_PKG" 2>/dev/null \
  | grep -qE "^\[GNUPG:\] VALIDSIG (.* )?${CHATGPT_KEY_FPR}( |$)" \
  || die "chatgpt-bin signature invalid"
rm -rf "$GH"
log "chatgpt-bin sha256 + signature OK (key $CHATGPT_KEY_FPR)"
mkdir -p "$A/tmp/chatgpt"
cp "$DL/$CHATGPT_PKG" "$DL/$CHATGPT_PKG.sig" "$DL/openai-repository-signing-key.gpg" "$A/tmp/chatgpt/"
inarch pacman-key --add /tmp/chatgpt/openai-repository-signing-key.gpg
inarch pacman-key --lsign-key "$CHATGPT_KEY_FPR"
inarch pacman -U --noconfirm "/tmp/chatgpt/$CHATGPT_PKG"
rm -rf "$A/tmp/chatgpt"
got=$(inarch pacman -Q chatgpt-bin | awk '{print $2}')
[[ $got == "$CHATGPT_VER" ]] || die "chatgpt-bin version $got != $CHATGPT_VER"
log "installed chatgpt-bin $got"
# register OpenAI's repo for updates exactly as install-arch.sh does
# (no -Sy here: the first normal 'pacman -Syu' on the installed system syncs it)
cat > "$A/etc/pacman.d/openai-chatgpt.conf" <<'EOF'
### THIS FILE IS AUTOMATICALLY CONFIGURED ###
# Remove it and its Include line to opt out of automatic package updates.
[openai-chatgpt]
SigLevel = Required DatabaseRequired TrustedOnly
Server = https://persistent.oaistatic.com/codex-app-prod/linux/arch/$arch
EOF
chown 0:0 "$A/etc/pacman.d/openai-chatgpt.conf"; chmod 644 "$A/etc/pacman.d/openai-chatgpt.conf"
if ! grep -qxF 'Include = /etc/pacman.d/openai-chatgpt.conf' "$A/etc/pacman.conf"; then
  printf '\n%s\n' 'Include = /etc/pacman.d/openai-chatgpt.conf' >> "$A/etc/pacman.conf"
fi
log "registered [openai-chatgpt] repo in the Arch stratum"

step "4m remove Muse (Chromium web-app launcher from 19.8; owner-approved)"
: > "$MUSE_LIST"
mapfile -t MUSE_PKGS < <(inarch pacman -Qq | grep -iE '^muse($|[-_.])' || true)
for pkg in "${MUSE_PKGS[@]}"; do
  [[ -n $pkg ]] || continue
  inarch pacman -Rns --noconfirm "$pkg"
  echo "pacman -Rns $pkg (Arch stratum)" >> "$MUSE_LIST"; log "removed package $pkg"
done
while read -r f; do
  [[ -n $f ]] || continue
  echo "${f#"$WORK"/}" >> "$MUSE_LIST"; log "deleted ${f#"$WORK"/}"
done < <(muse_scan rm "$P" "$A" "$D" "$L")
left=$(muse_scan list "$P" "$A" "$D" "$L")
[[ -z $left ]] || die "Muse leftovers: $left"
log "Muse removal: $(wc -l < "$MUSE_LIST") item(s) removed"

step "4g clean the chroot"
rm -f "$A/etc/sudoers.d/99-bayoubuild"
inarch userdel -r bayoubuild 2>/dev/null || inarch userdel bayoubuild
rm -rf "$A/tmp/build"
inarch pacman -Scc --noconfirm >/dev/null 2>&1 || true
rm -rf "$A"/var/cache/pacman/pkg/*
chroot_down
leftover=$(awk -F: '$1=="bayoubuild"' "$A/etc/passwd" "$A/etc/group" "$A/etc/shadow" 2>/dev/null || true)
[[ -z $leftover && ! -e $A/etc/sudoers.d/99-bayoubuild ]] || die "bayoubuild still present"

step "4i Claude desktop $CLAUDE_DESKTOP_VER in the Debian stratum (apt)"
[[ -x $D/usr/bin/apt-get && -d $D/var/lib/dpkg ]] || die "Debian stratum not found at $D"
fetch "$CLAUDE_DESKTOP_KEY_URL" "$DL/claude-desktop-key.asc"
fprs=$(gpg --batch --show-keys --with-colons "$DL/claude-desktop-key.asc" | awk -F: '$1=="fpr"{print $10}')
grep -qxF "$CLAUDE_DESKTOP_KEY_FPR" <<<"$fprs" || die "Claude desktop key fingerprint mismatch (got: $fprs)"
log "Claude desktop apt key fingerprint OK: $CLAUDE_DESKTOP_KEY_FPR"
install -D -o 0 -g 0 -m 644 "$DL/claude-desktop-key.asc" "$D/usr/share/keyrings/claude-desktop-archive-keyring.asc"
install -d -m 755 "$D/etc/apt/sources.list.d"
printf '%s\n' "$CLAUDE_DESKTOP_LIST" > "$D/etc/apt/sources.list.d/claude-desktop.list"
chown 0:0 "$D/etc/apt/sources.list.d/claude-desktop.list"; chmod 644 "$D/etc/apt/sources.list.d/claude-desktop.list"
deb_up
indeb apt-get update
# Recommends (QEMU/OVMF etc. for Cowork) are skipped to save space.
indeb apt-get install -y --no-install-recommends --download-only "claude-desktop=$CLAUDE_DESKTOP_VER"
CD_DEB=$D/var/cache/apt/archives/claude-desktop_${CLAUDE_DESKTOP_VER}_amd64.deb
[[ -f $CD_DEB ]] || die "apt did not download $CD_DEB"
check_sum sha256 "$CLAUDE_DESKTOP_SHA256" "$CD_DEB"
indeb apt-get install -y --no-install-recommends "claude-desktop=$CLAUDE_DESKTOP_VER"
got=$(indeb dpkg-query -W -f='${Version}' claude-desktop)
[[ $got == "$CLAUDE_DESKTOP_VER" ]] || die "claude-desktop version $got != $CLAUDE_DESKTOP_VER"
log "installed claude-desktop $got (Debian stratum)"
indeb apt-get clean
deb_down

left=$(nologin_scan "$A" "$P" "$D" "$L")
[[ -z $left ]] || die "app state/logins found in the image: $left"
log "no app logins/state under /root or /etc/skel"

# ================================================================ STEP 5
step "5 live rootfs fixes"
set_mode_if 4755 0:0 "$L/usr/bin/unix_chkpwd"
set_mode_if 4755 0:0 "$L/usr/sbin/unix_chkpwd"
if [[ -n ${FILES:-} ]]; then
  read -r -a LIVE_FILES <<<"$FILES"
elif git -C "$REPO" rev-parse --verify -q origin/main >/dev/null 2>&1; then
  mapfile -t LIVE_FILES < <(git -C "$REPO" diff --name-only --diff-filter=AMR origin/main...HEAD -- distro/archlive/airootfs \
                            | sed 's#^distro/archlive/airootfs/##')
else
  LIVE_FILES=(usr/local/share/bayouos/calamares/bayouos-bedrock-finalize.sh)
fi
FIN=usr/local/share/bayouos/calamares/bayouos-bedrock-finalize.sh
printf '%s\n' "${LIVE_FILES[@]}" | grep -qxF "$FIN" || LIVE_FILES+=("$FIN")
for rel in "${LIVE_FILES[@]}"; do
  [[ -n $rel ]] || continue
  if grep -qiE 'tailscale|jellyfin' <<<"$rel"; then log "skip (protected): $rel"; continue; fi
  src=$REPO/distro/archlive/airootfs/$rel
  [[ -f $src ]] || { log "skip (not in repo): $rel"; continue; }
  mode=644
  [[ -x $src || $rel == *.sh ]] && mode=755
  install -D -o 0 -g 0 -m "$mode" "$src" "$L/$rel"
  log "copied $rel (mode $mode)"
done
mkdir -p "$L/etc/systemd/system"
ln -sfn /dev/null "$L/etc/systemd/system/systemd-firstboot.service"
log "masked systemd-firstboot.service in the live rootfs"
printf 'BAYOUOS_PATCH_VERSION=%s\nBAYOUOS_PATCH_DATE=%s\n' "$NEW_VERSION" "$(date -u +%F)" > "$L/etc/bayouos-release-patch"
printf 'BAYOUOS_PATCH_VERSION=%s\nBAYOUOS_PATCH_DATE=%s\n' "$NEW_VERSION" "$(date -u +%F)" > "$P/etc/bayouos-release-patch"
chmod 644 "$L/etc/bayouos-release-patch" "$P/etc/bayouos-release-patch"

# ================================================================ STEP 6
step "6 re-squash payload and live rootfs"
# shellcheck disable=SC2086
mksquashfs "$P" "$PAYLOAD_SFS" $PAYLOAD_OPTS -noappend -xattrs -no-progress
rm -rf "$P"
rm -f "$SFS"
# shellcheck disable=SC2086
mksquashfs "$L" "$SFS" $LIVE_OPTS -noappend -xattrs -no-progress
rm -rf "$L"
( cd "$SFS_DIR" && sha512sum airootfs.sfs > airootfs.sha512 )
log "airootfs.sha512: $(cat "$SFS_DIR/airootfs.sha512")"
if [[ -f $SFS_DIR/airootfs.sfs.sig ]]; then
  rm -f "$SFS_DIR/airootfs.sfs.sig"
  if [[ -n ${GPG_KEY:-} ]]; then
    gpg --batch --detach-sign --local-user "$GPG_KEY" --output "$SFS_DIR/airootfs.sfs.sig" "$SFS"
    log "re-signed airootfs.sfs with $GPG_KEY"
  else
    log "WARNING: airootfs.sfs.sig removed; image is now UNSIGNED (no GPG_KEY given)"
  fi
fi

# ================================================================ STEP 7
step "7 rebuild ISO"
NEW_ISO=$OUT/$OUT_NAME
rm -f "$NEW_ISO"
# boot-opts.txt is xorriso's own shell-quoted output; --interval:...:'<orig.iso>'
# references keep pointing at the original ISO (boot images/MBR/GPT/EFI image).
eval "BOOT_OPTS=( $(tr '\n' ' ' < "$WORK/boot-opts.txt") )"
CLEAN=(); skip=0
for o in "${BOOT_OPTS[@]}"; do
  if [[ $skip == 1 ]]; then skip=0; continue; fi
  [[ $o == -V ]] && { skip=1; continue; }
  CLEAN+=("$o")
done
xorriso -as mkisofs "${CLEAN[@]}" -V "$VOLID" -o "$NEW_ISO" "$T"
xorriso -indev "$NEW_ISO" -report_el_torito plain > "$WORK/boot-new-plain.txt" 2>&1
NEW_VOLID=$(xorriso -indev "$NEW_ISO" -pvd_info 2>/dev/null | sed -n "s/^Volume Id *: *//p" | head -n1)
echo "--- original El Torito ---"; grep -vE '^(xorriso|Drive|Media|Boot record|Volume id)' "$WORK/boot-orig-plain.txt" || true
echo "--- new El Torito ---";      grep -vE '^(xorriso|Drive|Media|Boot record|Volume id)' "$WORK/boot-new-plain.txt" || true
log "volume id original='$VOLID' new='$NEW_VOLID'"
[[ $NEW_VOLID == "$VOLID" ]] || die "volume id changed"
diff <(grep -E '^El Torito boot img' "$WORK/boot-orig-plain.txt" | awk '{print $1,$2,$3,$4,$5,$6,$7}') \
     <(grep -E '^El Torito boot img' "$WORK/boot-new-plain.txt"  | awk '{print $1,$2,$3,$4,$5,$6,$7}') \
  || die "El Torito boot image table differs"
rm -rf "$T"

# ================================================================ STEP 8
step "8 verify without booting"
V=$OUT/VERIFY.txt; : > "$V"
vlog() { echo "$*" | tee -a "$V"; }
fail=0
mount -o loop,ro "$NEW_ISO" "$MNT/iso"
NSFS=$(find "$MNT/iso" -name airootfs.sfs | head -n1)
( cd "$(dirname "$NSFS")" && sha512sum -c airootfs.sha512 ) >>"$V" 2>&1 || { vlog "FAIL airootfs.sha512"; fail=1; }
mount -o loop,ro "$NSFS" "$MNT/live"
mount -o loop,ro "$MNT/live/usr/local/share/bayouos/bayouos-root.sfs" "$MNT/payload"
VA=$MNT/payload/bedrock/strata/arch
vlog "BayouOS $NEW_VERSION verification $(date -u +%FT%TZ)"
vlog "ISO sha256: $(sha256sum "$NEW_ISO" | awk '{print $1}')"
vlog "volume id: $NEW_VOLID"
chk_mode() { # path want
  local s; s=$(stat -c '%a %u:%g' "$1" 2>/dev/null || echo missing)
  if [[ $s == "$2" ]]; then vlog "OK   $s ${1#"$MNT"/}"; else vlog "FAIL $s (want $2) ${1#"$MNT"/}"; fail=1; fi
}
for root in "$VA" "$MNT/live"; do
  for p in usr/bin/unix_chkpwd usr/sbin/unix_chkpwd; do
    [[ -f $root/$p && ! -L $root/$p ]] && chk_mode "$root/$p" "4755 0:0"
  done
done
[[ -f $MNT/live/etc/bayouos-release-patch ]] && vlog "OK   live /etc/bayouos-release-patch" || { vlog "FAIL release-patch"; fail=1; }
LOCALDB=$VA/var/lib/pacman/local
if ls "$LOCALDB" | grep -qiE '^bitwarden'; then vlog "FAIL bitwarden package still installed"; fail=1; else vlog "OK   no bitwarden packages"; fi
for f in usr/bin/bw usr/bin/bitwarden-desktop opt/Bitwarden; do
  for root in "$VA" "$MNT/payload"; do [[ -e $root/$f ]] && { vlog "FAIL leftover $root/$f"; fail=1; }; done
done
for pv in "1password-$EXP_1PASSWORD" "1password-cli-$EXP_OPCLI" "grok-bot-$EXP_GROKBOT" \
          "cursor-$EXP_CURSOR" "antigravity-ide-$EXP_AGIDE" "antigravity-$EXP_AGAPP"; do
  if compgen -G "$LOCALDB/$pv-*" >/dev/null; then vlog "OK   $(basename "$(compgen -G "$LOCALDB/$pv-*" | head -n1)")"; else vlog "FAIL $pv not installed"; fail=1; fi
done
if [[ -d $LOCALDB/chatgpt-bin-$CHATGPT_VER ]]; then vlog "OK   chatgpt-bin-$CHATGPT_VER"; else vlog "FAIL chatgpt-bin $CHATGPT_VER not installed"; fail=1; fi
if grep -qxF 'Include = /etc/pacman.d/openai-chatgpt.conf' "$VA/etc/pacman.conf" && [[ -f $VA/etc/pacman.d/openai-chatgpt.conf ]]; then
  vlog "OK   [openai-chatgpt] repo registered"
else vlog "FAIL [openai-chatgpt] repo not registered"; fail=1; fi
VD=$MNT/payload/bedrock/strata/debian
cdv=$(awk -v RS= '/(^|\n)Package: claude-desktop\n/ && /\nStatus: install ok installed/' "$VD/var/lib/dpkg/status" 2>/dev/null \
      | sed -n 's/^Version: //p' | head -n1)
if [[ $cdv == "$CLAUDE_DESKTOP_VER" ]]; then vlog "OK   claude-desktop $cdv (Debian stratum)"; else vlog "FAIL claude-desktop '$cdv' != $CLAUDE_DESKTOP_VER"; fail=1; fi
[[ -f $VD/etc/apt/sources.list.d/claude-desktop.list && -f $VD/usr/share/keyrings/claude-desktop-archive-keyring.asc ]] \
  && vlog "OK   claude-desktop apt source + keyring" || { vlog "FAIL claude-desktop apt source/keyring missing"; fail=1; }
desk_ok() { # label root glob...
  local label=$1 root=$2 g m; shift 2
  for g in "$@"; do
    for m in "$root"/usr/share/applications/$g; do
      if [[ -f $m ]]; then vlog "OK   $label desktop entry ${m#"$MNT"/}"; return 0; fi
    done
  done
  vlog "FAIL no .desktop for $label"; fail=1
}
shopt -s nocaseglob
desk_ok cursor          "$VA" cursor.desktop
desk_ok antigravity-ide "$VA" antigravity-ide.desktop
desk_ok antigravity     "$VA" antigravity.desktop
desk_ok chatgpt         "$VA" '*chatgpt*.desktop'
desk_ok claude-desktop  "$VD" '*claude*.desktop'
shopt -u nocaseglob
vlog "--- Muse removed during patching ---"
if [[ -s $MUSE_LIST ]]; then tee -a "$V" < "$MUSE_LIST"; else vlog "(nothing matched)"; fi
left=$(muse_scan list "$MNT/payload" "$VA" "$VD" "$MNT/live")
if [[ -z $left ]]; then vlog "OK   no Muse left"; else vlog "FAIL Muse leftovers:"; vlog "$left"; fail=1; fi
if ls "$LOCALDB" | grep -qiE '^muse($|[-_.])'; then vlog "FAIL muse package still installed"; fail=1; fi
left=$(nologin_scan "$MNT/payload" "$VA" "$VD" "$MNT/live")
if [[ -z $left ]]; then vlog "OK   no app logins/state in /root or /etc/skel"; else vlog "FAIL app state baked in:"; vlog "$left"; fail=1; fi
for b in codex/codex claude/claude antigravity/antigravity cursor-agent/cursor-agent; do
  if [[ -x $VA/opt/ai-cli/$b ]]; then vlog "OK   /opt/ai-cli/$b"; else vlog "FAIL /opt/ai-cli/$b"; fail=1; fi
done
vlog "pins: codex $CODEX_VER, claude $CLAUDE_VER, antigravity $AGY_VER, cursor-agent $CURSOR_VER"
vlog "desktop apps: cursor $EXP_CURSOR, antigravity-ide $EXP_AGIDE, antigravity $EXP_AGAPP, chatgpt-bin $CHATGPT_VER, claude-desktop $CLAUDE_DESKTOP_VER"
umount "$MNT/payload"; umount "$MNT/live"; umount "$MNT/iso"
[[ $fail == 0 ]] || die "verification failed, see $V"
vlog "RESULT: PASS"

# ================================================================ STEP 9
step "9 split and checksum"
( cd "$OUT"
  rm -f "$OUT_NAME".part-*
  split -b "$PART_SIZE" -a 2 "$OUT_NAME" "$OUT_NAME.part-"
  sha256sum "$OUT_NAME" "$OUT_NAME".part-* > SHA256SUMS )
cat "$OUT/SHA256SUMS"
log "done: $NEW_ISO"
