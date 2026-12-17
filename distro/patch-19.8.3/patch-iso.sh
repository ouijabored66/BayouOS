#!/usr/bin/env bash
# BayouOS 19.8 -> 19.8.3 ISO patcher (no VM needed).
#
# Usage (as root, x86_64 Debian or Arch host):
#   distro/patch-19.8.3/patch-iso.sh <orig.iso> <workdir> <outdir>
# Host tools: squashfs-tools xorriso libarchive-tools(bsdtar) zstd curl gpg
#             coreutils util-linux git python3 (optional: cosign, shellcheck)
# Env:  FILES="a b ..."  override the list of distro/archlive/airootfs files
#                        copied into the live rootfs (paths relative to airootfs/)
#       GPG_KEY=<keyid>   re-sign airootfs.sfs (otherwise the .sig is dropped)
#       SKIP_FREE_CHECK=1 skip the workdir and outdir space checks
#
# ---------------------------------------------------------------------------
# Provenance of every pin
#  * Input ISO bayouos-19.8.iso: sha256 below, 15,604,318,208 bytes, as
#    published in the 19.8 GitHub (split) release.
#  * 1Password signing key fingerprint 3FEF9748469ADBE15DA7CA80AC2D62742012EA22
#    from https://downloads.1password.com/linux/keys/1password.asc (also the
#    validpgpkeys in distro/aur/1password{,-cli}/PKGBUILD).
#  * 1password 8.12.48, 1password-cli 2.43.0: sha256 pins live
#    in the PKGBUILDs of this repo (distro/aur/*).
#  * Grok Bot 1.11.3: SHA256 from the signed Cursor apt index.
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
#  * ChatGPT desktop (chatgpt-bin 26.1212.42035-1, bundles ChatGPT + Codex):
#    OpenAI's Arch repo, as used by
#    https://persistent.oaistatic.com/codex-app-prod/linux/install-arch.sh;
#    package sha256 pinned + detached .sig verified against the repository key,
#    fingerprint 3BFA0E4AE8B8CC16A2D9BA684A3B4A566C4660E4.
#  * Claude desktop 19.28495.1: Anthropic's apt repo (Debian/Ubuntu only, so it
#    goes into the Debian stratum); key fingerprint
#    31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE, apt verifies Release.gpg ->
#    Packages -> .deb, and the .deb sha256 is pinned here as well.
#  * Muse for Linux (muse-for-linux 0.1.0.r1.g55e6d58-1): unofficial Electron
#    wrapper for Meta Muse Web (https://github.com/itonia149/muse-for-linux,
#    commit 55e6d5842cf82b6e5af47f8f549412d91fd10f59); sha256 pin in
#    distro/aur/muse-for-linux/PKGBUILD (no upstream signature).
# ---------------------------------------------------------------------------
set -euo pipefail
umask 022

ORIG_SHA256=3924420d7ff1ffae3e50f6b68f591bdd9e9d0b45bc13bd935d07140b0d2e07b4
ORIG_SIZE=15604318208
NEW_VERSION=19.8.3
OUT_NAME=bayouos-${NEW_VERSION}.iso
PART_SIZE=1950000000

OP_KEY_URL=https://downloads.1password.com/linux/keys/1password.asc
OP_KEY_FPR=3FEF9748469ADBE15DA7CA80AC2D62742012EA22
EXP_1PASSWORD=8.12.48
EXP_OPCLI=2.43.0
EXP_GROKBOT=1.11.3
EXP_CURSOR=3.33.38
EXP_AGIDE=2.10.0
EXP_AGAPP=2.39.0
EXP_MUSE=0.1.0.r1.g55e6d58

CHATGPT_VER=26.1212.42035-1
CHATGPT_BASE=https://persistent.oaistatic.com/codex-app-prod/linux/arch/26.1212.42035
CHATGPT_PKG=chatgpt-bin-${CHATGPT_VER}-x86_64.pkg.tar.zst
CHATGPT_URL=${CHATGPT_BASE}/x86_64/${CHATGPT_PKG}
CHATGPT_KEY_URL=${CHATGPT_BASE}/repository-signing-key.gpg
CHATGPT_SHA256=8a8961e64d9c40a33852b007b9b3cb032a553af9368c3385dd93e4468549f672
CHATGPT_KEY_FPR=3BFA0E4AE8B8CC16A2D9BA684A3B4A566C4660E4

CLAUDE_DESKTOP_VER=19.28495.1
CLAUDE_DESKTOP_KEY_URL=https://downloads.claude.ai/claude-desktop/key.asc
CLAUDE_DESKTOP_KEY_FPR=31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE
CLAUDE_DESKTOP_SHA256=ee0369ee509df6869a6181ea3cf25d0815a8fb802899ab5951b262e468f5b011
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
PIN_HELPER=usr/lib/bayouos/bayouos-pin-chkpwd
SIGNIN_APPLY=usr/lib/bayouos/bayouos-signin-apply
WALLET_PAM=usr/lib/security/pam_bayouos_wallet.so
SIGNIN_MODULE=usr/lib/calamares/modules/bayousignin
SIGNIN_PLUGIN=$SIGNIN_MODULE/libcalamares_viewmodule_bayousignin.so
SIGNIN_CONF=etc/calamares/modules/bayousignin.conf
CALAMARES_SETTINGS=etc/calamares/settings.conf
WALLET_SCRIPT=usr/local/share/bayouos/calamares/bayouos-wallet-config.sh
WALLET_CONFIG=etc/calamares/modules/shellprocess-walletconfig.conf
OLD_WALLET_SCRIPT=usr/local/share/bayouos/calamares/bayouos-nowallet.sh
OLD_WALLET_CONFIG=etc/calamares/modules/shellprocess-nowallet.conf

# ---------------------------------------------------------------- helpers
step() { printf '\n===== [patch-19.8.3] STEP %s =====\n' "$*"; }
log()  { printf '[patch-19.8.3] %s\n' "$*"; }
die()  { printf '[patch-19.8.3] FATAL: %s\n' "$*" >&2; exit 1; }

SCRIPT_DIR=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
# shellcheck source=clean-workdir.sh
source "$SCRIPT_DIR/clean-workdir.sh"

CHROOT_MOUNTS=()
RESOLV_BACKUP=""
D_RESOLV_BACKUP=""

# gpg-agent/dirmngr started by pacman or gpg inside a chroot keep it busy and block umount/userdel
kill_chroot_procs() {
  local p r
  for p in /proc/[0-9]*; do
    r=$(readlink "$p/root" 2>/dev/null) || continue
    if [[ $r == "$WORK"/* ]]; then kill "${p#/proc/}" 2>/dev/null || true; fi
  done
  sleep 1
}

cleanup() {
  local rc=$?
  trap - EXIT
  trap '' INT TERM
  set +e
  unmount_work || rc=1
  restore_resolv
  restore_d_policy
  restore_d_resolv
  [[ $rc -ne 0 ]] && log "aborted with exit code $rc (workdir kept: $WORK)"
  exit $rc
}

restore_resolv() {
  [[ -n $RESOLV_BACKUP ]] || return 0
  rm -f "$RESOLV_ROOT/etc/resolv.conf"
  if [[ $RESOLV_BACKUP == "<symlink>"* ]]; then
    ln -s "${RESOLV_BACKUP#<symlink>}" "$RESOLV_ROOT/etc/resolv.conf"
  elif [[ $RESOLV_BACKUP != "<none>" ]]; then
    mv "$RESOLV_BACKUP" "$RESOLV_ROOT/etc/resolv.conf"
  fi
  RESOLV_BACKUP=""
}

mount_chroot() {
  local root=$1 d
  [[ $root == "${WORK:?}"/* && $(realpath -e -- "$root") == "$root" ]] || die "unsafe chroot: $root"
  # CheckSpace needs the root filesystem in the chroot's /proc/self/mounts.
  if ! mountpoint -q "$root"; then
    mount --bind "$root" "$root"
    CHROOT_MOUNTS+=("$root")
  fi
  mount --make-private "$root"
  for d in dev proc sys run; do
    [[ ! -L $root/$d ]] || die "unsafe bind target: $root/$d"
    mkdir -p "$root/$d"
    mount --rbind "/$d" "$root/$d"
    CHROOT_MOUNTS+=("$root/$d")
    mount --make-rslave "$root/$d"
  done
}

chroot_up() {
  RESOLV_ROOT=${1:-$A}
  mount_chroot "$RESOLV_ROOT"
  if [[ -L $RESOLV_ROOT/etc/resolv.conf ]]; then
    RESOLV_BACKUP="<symlink>$(readlink "$RESOLV_ROOT/etc/resolv.conf")"
  elif [[ -e $RESOLV_ROOT/etc/resolv.conf ]]; then
    RESOLV_BACKUP=$WORK/resolv.conf.orig; cp -a "$RESOLV_ROOT/etc/resolv.conf" "$RESOLV_BACKUP"
  else
    RESOLV_BACKUP="<none>"
  fi
  rm -f "$RESOLV_ROOT/etc/resolv.conf"
  cp -L /etc/resolv.conf "$RESOLV_ROOT/etc/resolv.conf"
}

unmount_work() {
  local i m
  kill_chroot_procs
  for ((i=${#CHROOT_MOUNTS[@]}-1; i>=0; i--)); do
    m=${CHROOT_MOUNTS[i]}
    [[ $m == "${WORK:?}"/* ]] || return 1
    umount -R -c -- "$m" 2>/dev/null || umount -R -l -c -- "$m" 2>/dev/null || true
  done
  CHROOT_MOUNTS=()
  sweep_mounts "$WORK"
}

chroot_down() {
  unmount_work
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
  mount_chroot "$D"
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

# Allow namespace tests to source the real mount and cleanup functions.
[[ ${BASH_SOURCE[0]} == "$0" ]] || return 0

[[ $# -eq 3 ]] || die "usage: $0 <orig.iso> <workdir> <outdir>"
[[ $EUID -eq 0 ]] || die "must run as root"
[[ $(uname -m) == x86_64 ]] || die "x86_64 host required"

# Re-exec in a private (slave) mount namespace: no mount made below propagates
# to the host or Bedrock strata, and the kernel drops them when we exit, even
# on SIGKILL. The cleanup trap and sweep_mounts stay as a second layer.
if [[ ${BAYOU_PATCH_NS:-} != 1 ]]; then
  command -v unshare >/dev/null || die "missing host tool: unshare"
  export BAYOU_PATCH_NS=1
  exec unshare --mount --propagation slave -- "$BASH" "$(readlink -f "${BASH_SOURCE[0]}")" "$@"
fi

REPO=$(cd "$SCRIPT_DIR/../.." && pwd)
ORIG_ISO=$(readlink -f "$1")
mkdir -p "$2" "$3"
WORK=$(readlink -f "$2")
OUT=$(readlink -f "$3")

for t in unsquashfs mksquashfs xorriso bsdtar gzip zstd curl gpg sha256sum sha512sum split mount mountpoint umount chroot timeout python3; do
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
RESOLV_ROOT=$A
[[ $WORK != / ]] || die "invalid workdir"
[[ ! -e $T && ! -e $L && ! -e $P && ! -e $MNT && ! -L $MNT ]] || die "workdir not clean (iso-tree/live/payload/mnt exist); use a fresh workdir"
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

indeb() { chroot "$D" /usr/bin/env -i PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
          HOME=/root LANG=C.UTF-8 DEBIAN_FRONTEND=noninteractive "$@"; }

# ---- Muse removal (owner-approved). Exact name patterns only:
# ^muse$ or ^muse[-_.] (case-insensitive), muse*.service/.timer units whose
# name is muse or muse[-_.@]..., and .desktop files whose Exec= has the word
# 'muse' or whose Name= is exactly Muse. Never 'museum', 'gst-plugins', or the
# new 'muse-for-linux' Electron wrapper package.
is_muse_name() {
  local n=${1,,}
  [[ $n == muse-for-linux || $n == muse-for-linux[-.]* ]] && return 1
  [[ $n =~ ^\.?muse($|[-_.]) ]]
}
is_muse_desktop() { # file
  [[ -f $1 ]] || return 1
  [[ $(basename "$1") == muse-for-linux.desktop ]] && return 1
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
        case ${f,,} in *tailscale*|*jellyfin*|*muse-for-linux*) continue ;; esac
        if is_muse_name "$(basename "$f")" || { [[ $f == *.desktop ]] && is_muse_desktop "$f"; }; then
          echo "$f"
          if [[ $mode == rm ]]; then rm -rf --one-file-system -- "$f"; fi
        fi
      done
    done
    for dir in "${MUSE_UNIT_DIRS[@]}"; do
      in_root "$R" "$R/$dir" || continue
      find "$R/$dir" -maxdepth 2 \( -type f -o -type l \) -regextype posix-extended \
        -iregex '.*/muse([-_.@][^/]*)?\.(service|timer)' -print | while read -r f; do
          case ${f,,} in *tailscale*|*jellyfin*|*muse-for-linux*) continue ;; esac
          echo "$f"; if [[ $mode == rm ]]; then rm -f "$f"; fi; done
    done
    for dir in "${MUSE_ICON_DIRS[@]}"; do
      in_root "$R" "$R/$dir" || continue
      find "$R/$dir" \( -type f -o -type l \) -iname 'muse.*' -print | while read -r f; do
          case ${f,,} in *tailscale*|*jellyfin*|*muse-for-linux*) continue ;; esac
          echo "$f"; if [[ $mode == rm ]]; then rm -f "$f"; fi; done
    done
  done
  return 0
}

# no logins/app state baked in: <root...>
NOLOGIN_PATTERNS=(.cursor .config/Cursor .antigravity '.config/Antigravity*' .config/ChatGPT .config/Claude
  .grok .grok-build '.config/Grok*' '.config/grok*' .config/Cursor/User/globalStorage/auth.json)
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

signin_settings() { # patch|verify settings.conf
  python3 - "$@" <<'PY'
import re
import sys
from pathlib import Path

action, filename = sys.argv[1:]
path = Path(filename)
with path.open(newline="") as stream:
    lines = stream.readlines()

def entry(text):
    return text.split("#", 1)[0].strip()

def require(condition, message):
    if not condition:
        sys.exit(f"{filename}: {message}")

def one(indices, description):
    require(len(indices) == 1, f"expected one {description}, found {len(indices)}")
    return indices[0]

def section(name):
    start = one([i for i, line in enumerate(lines)
                 if not line[0].isspace() and entry(line) == f"{name}:"], name)
    end = next((i for i in range(start + 1, len(lines))
                if re.match(r"^[\w-]+:", lines[i])), len(lines))
    return start, end

instance_start, instance_end = section("instances")
sequence_start, sequence_end = section("sequence")
sections = {"show": [], "exec": []}
block = []
for i in range(sequence_start + 1, sequence_end):
    start = re.fullmatch(r"-\s+(show|exec):", entry(lines[i]))
    if start:
        block = []
        sections[start[1]].append(block)
    elif entry(lines[i]):
        block.append(i)

def items(block, name):
    return [i for i in block if re.fullmatch(r"-\s+" + re.escape(name), entry(lines[i]))]

def instances(name):
    return [i for i in range(instance_start + 1, instance_end)
            if re.fullmatch(r"-\s+id:\s+" + re.escape(name), entry(lines[i]))]

exec_block = one(sections["exec"], "exec list")
show_block = one([block for block in sections["show"] if items(block, "users")],
                 "show list containing users")
old, new = "bayouos-nowallet", "bayouos-walletconfig"
old_job, new_job = (f"shellprocess@{name}" for name in (old, new))
changes = {}

# Remove the obsolete theme instance and its job without rewriting other modules.
theme = "bayouos-sddmtheme"
if action == "patch":
    for i in instances(theme):
        changes[i] = ""
        for j in range(i + 1, instance_end):
            if re.match(r"\s*-\s+id:", lines[j]):
                break
            if entry(lines[j]):
                changes[j] = ""
    for i in items(exec_block, f"shellprocess@{theme}"):
        changes[i] = ""
else:
    require(not any("sddmtheme" in entry(line) for line in lines), "obsolete theme reference")


def insert_item(i, name):
    indent = re.match(r"\s*", lines[i]).group()
    newline = "\r\n" if lines[i].endswith("\r\n") else "\n"
    return indent + "- " + name + newline

for name, block in (("show", show_block), ("exec", exec_block)):
    user = one(items(block, "users"), f"users entry in {name}")
    signin = items(block, "bayousignin")
    if action == "patch":
        require(not signin, f"unexpected bayousignin entry in {name}")
        changes[user] = lines[user] + insert_item(user, "bayousignin")
    else:
        require(len(signin) == 1 and block.index(signin[0]) == block.index(user) + 1,
                f"expected bayousignin immediately after users in {name}")

def wallet_instance_config(i, config):
    end = next((j for j in range(i + 1, instance_end)
                if re.match(r"\s*-\s+id:", lines[j])), instance_end)
    stanza = range(i + 1, end)
    one([j for j in stanza if re.fullmatch(r"module:\s+shellprocess", entry(lines[j]))],
        "wallet instance shellprocess module")
    return one([j for j in stanza
                if re.fullmatch(r"config:\s+" + re.escape(config), entry(lines[j]))],
               f"wallet instance config {config}")

if action == "patch":
    require(not instances(new) and not items(exec_block, new_job), "unexpected walletconfig entries")
    old_refs = [i for i, line in enumerate(lines) if "nowallet" in entry(line)]
    if old_refs:
        instance = one(instances(old), "nowallet instance")
        config = wallet_instance_config(instance, "shellprocess-nowallet.conf")
        job = one(items(exec_block, old_job), "nowallet exec entry")
        require(set(old_refs) == {instance, config, job}, "unexpected nowallet references")
        for i in (instance, config, job):
            changes[i] = lines[i].replace("nowallet", "walletconfig", 1)
    else:
        anchor = "bayouos-etcmirror" if items(exec_block, "shellprocess@bayouos-etcmirror") else "bayouos-chrootcleanup"
        job = one(items(exec_block, f"shellprocess@{anchor}"), f"{anchor} exec anchor")
        instance = one(instances(anchor), f"{anchor} instance anchor")
        newline = "\r\n" if lines[instance].endswith("\r\n") else "\n"
        indent = re.match(r"\s*", lines[instance]).group()
        changes[instance] = "".join(indent + line + newline for line in (
            "- id:          bayouos-walletconfig", "  module:      shellprocess",
            "  config:      shellprocess-walletconfig.conf", "  weight:      1",
        )) + lines[instance]
        changes[job] = insert_item(job, new_job) + lines[job]
        print(f"no nowallet entry in live settings.conf; inserted walletconfig before {anchor}")
    with path.open("w", newline="") as stream:
        stream.writelines(changes.get(i, line) for i, line in enumerate(lines))
else:
    require(not any("nowallet" in entry(line) for line in lines), "found obsolete nowallet reference")
    wallet_instance_config(one(instances(new), "walletconfig instance"), "shellprocess-walletconfig.conf")
    one(items(exec_block, new_job), "walletconfig exec entry")
PY
}

kwallet_auth_ok() { grep -Eq '^[[:space:]]*-?auth[[:space:]]+[^#]*pam_kwallet5\.so([[:space:]]|$)' "$1"; }
kwallet_session_ok() { grep -Eq '^[[:space:]]*-?session[[:space:]]+[^#]*pam_kwallet5\.so[[:space:]]+[^#]*auto_start([[:space:]]|$)' "$1"; }

# Only the payload has a desktop. The live installer runs directly on Xorg.
XFCE_PKGS=(exo garcon thunar thunar-volman tumbler xfce4-appfinder xfce4-panel
  xfce4-power-manager xfce4-session xfce4-settings xfce4-terminal xfconf xfdesktop
  xfwm4 xfce4-whiskermenu-plugin xfce4-screensaver xfce4-notifyd xfce4-clipman-plugin
  xfce4-pulseaudio-plugin xorg-xinit xorg-server webp-pixbuf-loader fuse2
  network-manager-applet blueman pavucontrol mousepad ristretto xfce4-screenshooter
  thunar-archive-plugin file-roller atril xfce4-taskmanager mugshot polkit-gnome
  lightdm lightdm-gtk-greeter xdg-desktop-portal-gtk)
REMOVE_PKGS=(ark aurorae bayouos-plasma-x11-session bluedevil breeze breeze-cursors
  discover dolphin gwenview isoimagewriter k3b kactivitymanagerd kate kde-cli-tools
  kdecoration kdesu kglobalacceld kio-extras kio-fuse kmenuedit knighttime kolourpaint
  konsole kpipewire krunner kscreenlocker ksystemstats kwayland kwin kwin-x11
  layer-shell-qt libkscreen libksysguard libplasma milou ocean-sound-theme okular
  plasma-activities plasma-activities-stats plasma-desktop plasma-integration
  plasma-keyboard plasma-nm plasma-pa plasma-workspace plasma5support polkit-kde-agent
  powerdevil qqc2-breeze-style signon-kwallet-extension spectacle systemsettings union
  xdg-desktop-portal-kde bayouos-theme-chromeos kaccounts-integration sddm)
OLD_AUTOSTART=(baloo_file gmenudbusmenuproxy kaccess org.kde.discover.notifier
  org.kde.plasma-fallback-session-restore org.kde.plasmashell
  polkit-kde-authentication-agent-1 powerdevil xembedsniproxy)
PLASMA_SESSIONS=(wayland-sessions/plasma.desktop wayland-sessions/plasmawayland.desktop
  xsessions/plasma.desktop xsessions/plasmax11.desktop)
WALLPAPER=usr/share/wallpapers/BayouOS/contents/images/bayouos-wallpaper.webp
XFCONF=xfce4/xfconf/xfce-perchannel-xml
ASSETS=$SCRIPT_DIR/assets
PROFILE=usr/local/bin/bayouos-profile-select
PROFILE_UNIT=etc/systemd/system/bayouos-profile-select.service
DM_LINK=etc/systemd/system/display-manager.service

pac_install() {
  local cache=$A/var/cache/pacman/pkg targets name file url
  local -a args=("$@" --needed --noconfirm)
  inarch pacman "${args[@]}" -w || true
  targets=$(inarch pacman "${args[@]}" -p --print-format '%n %f')
  while read -r name file; do
    [[ -n $name && ! -s $cache/$file ]] || continue
    url=https://archive.archlinux.org/packages/${name:0:1}/$name/$file
    fetch "$url" "$cache/$file"
    fetch "$url.sig" "$cache/$file.sig"
  done <<< "$targets"
  inarch pacman "${args[@]}"
}

install_xfce() { # mounted Arch stratum
  local root=$1
  # Refresh once, then include the full upgrade in the first install.
  inarch pacman -Sy --noconfirm
  pac_install -Su "${XFCE_PKGS[@]}"
  inarch pacman -Q "${XFCE_PKGS[@]}"
  [[ -s $root/usr/share/xsessions/xfce.desktop ]] || die "missing XFCE X11 session in $root"
}

remove_plasma_sessions() {
  local root=$1 share=$1/usr/share f owner
  for f in "${PLASMA_SESSIONS[@]}"; do rm -f "$share/$f"; done
  for f in /usr/bin/kwin_x11 /usr/bin/startplasma-x11; do
    [[ -e $root$f || -L $root$f ]] || continue
    if [[ -x $root/usr/bin/pacman && -d $root/var/lib/pacman/local ]]; then
      if owner=$(chroot "$root" env LC_ALL=C pacman -Qo "$f" 2>&1); then
        log "keeping $owner"
      elif [[ $owner == "error: No package owns $f" ]]; then
        rm -f "$root$f"
      else
        die "cannot establish ownership of $root$f: $owner"
      fi
    else
      rm -f "$root$f"
    fi
  done
}

desktop_files() {
  local root=$1 share=$1/usr/share theme
  remove_plasma_sessions "$root"
  [[ -s $root/$WALLPAPER ]] || die "missing BayouOS wallpaper: $root/$WALLPAPER"
  install -d "$share/themes" "$share/icons" "$share/backgrounds/xfce"
  ln -sfn "/$WALLPAPER" "$share/backgrounds/xfce/xfce-x.svg"
  bsdtar -xf "$ASSETS/ChromeOS-Dark.tar.gz" -C "$share/themes"
  bsdtar -xf "$ASSETS/Tela-icons-usr-share.tar.gz" -C "$share/icons"
  if [[ -x $root/usr/bin/gtk-update-icon-cache ]]; then
    for theme in Tela Tela-dark Tela-light; do
      chroot "$root" gtk-update-icon-cache -f "/usr/share/icons/$theme"
    done
  fi
}

clean_defaults() {
  local rc
  grep -riE 'dylan[r]|bayouos-ms7c56|/home/|kcmshell|kwriteconfig|plasmashell|startplasma|konsole|dolphin' "$@" && return 1
  rc=$?
  [[ $rc == 1 ]]
}

desktop_defaults() { # root, stratum providing the applications
  local root=$1 apps=$2 etc=$1/etc skel=$1/etc/skel/.config launcher
  rm -f "$etc/sddm.conf" "$etc/sddm.conf.d/"{10-bayouos,99-xfce}.conf \
    "$root/var/lib/sddm/state.conf" "$etc/pam.d/sddm" "$skel/kdeglobals"
  install -Dm644 "$ASSETS/50-bayouos.conf" "$etc/lightdm/lightdm.conf.d/50-bayouos.conf"
  install -Dm644 "$ASSETS/lightdm-gtk-greeter.conf" -t "$etc/lightdm"
  install -Dm644 "$LIVE_TREE/$PROFILE_UNIT" "$root/$PROFILE_UNIT"
  ln -sfn /usr/lib/systemd/system/lightdm.service "$root/$DM_LINK"
  if in_root "$root" "$root/usr/local/bin"; then
    install -Dm755 "$LIVE_TREE/$PROFILE" "$root/$PROFILE"
  fi
  install -Dm644 "$ASSETS/mimeapps.list" -t "$skel"
  install -Dm644 "$ASSETS/helpers.rc" -t "$skel/xfce4"
  install -Dm644 "$ASSETS"/xfconf/*.xml -t "$skel/$XFCONF"
  install -Dm644 "$ASSETS/xfconf/xfce4-desktop.xml" "$etc/xdg/$XFCONF/xfce4-desktop.xml"
  for launcher in launcher-{13..16}; do
    install -Dm644 "$ASSETS/panel/$launcher"/*.desktop -t "$skel/xfce4/panel/$launcher"
  done
  if [[ -x $apps/usr/bin/kdeconnect-indicator ]]; then
    install -Dm644 "$ASSETS/autostart/kdeconnect-indicator-xfce.desktop" -t "$etc/xdg/autostart"
    install -Dm644 "$ASSETS/autostart/org.kde.kdeconnect.daemon.desktop" -t "$skel/autostart"
  fi
  if [[ $apps == "$A" || -f "$apps/opt/Grok Bot/grok-bot" ]]; then
    if in_root "$root" "$root/usr/local/bin"; then
      install -Dm755 "$ASSETS/grok-bot-keepalive" "$root/usr/local/bin/grok-bot-keepalive"
    fi
    install -Dm644 "$ASSETS/autostart/grok-bot-xfce.desktop" -t "$etc/xdg/autostart"
  fi
  clean_defaults "$skel/xfce4" "$skel/mimeapps.list" "$etc/xdg/$XFCONF/xfce4-desktop.xml" || die "unsafe XFCE defaults in $root"
}

# ================================================================ STEP 1
step "1 verify input ISO and free space"
[[ -f $ORIG_ISO ]] || die "no such ISO: $ORIG_ISO"
size=$(stat -c %s "$ORIG_ISO")
[[ $size -eq $ORIG_SIZE ]] || die "size $size != $ORIG_SIZE"
check_sha256() { local got; got=$(sha256sum "$ORIG_ISO" | awk '{print $1}'); [[ $got == "$ORIG_SHA256" ]] || die "ISO sha256 $got != $ORIG_SHA256"; }
check_sha256; log "input ISO sha256 OK"
check_space() {
  local free
  free=$(df -B1 --output=avail "$1" | tail -1)
  log "$1 has $((free / 1000000000)) GB free (need $2 GB)"
  (( free >= $2 * 1000000000 )) || die "not enough free space in $1"
}
if [[ ${SKIP_FREE_CHECK:-0} != 1 ]]; then
  check_space "$WORK" 90
  check_space "$OUT" 40
fi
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
chroot_up "$A"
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
    [[ -e $R/$f || -L $R/$f ]] && { rm -rf --one-file-system -- "${R:?}/$f"; log "deleted ${R#"$WORK"/}/$f"; }
  done
  shopt -s nullglob nocaseglob
  for f in "$R"/usr/share/applications/bitwarden*.desktop "$R"/usr/share/applications/com.bitwarden*.desktop \
           "$R"/etc/skel/Desktop/*bitwarden*.desktop "$R"/etc/skel/.local/share/applications/*bitwarden*.desktop \
           "$R"/home/*/Desktop/*bitwarden*.desktop; do
    case ${f,,} in *tailscale*|*jellyfin*) continue ;; esac
    rm -f "$f"; log "deleted ${f#"$WORK"/}"
  done
  shopt -u nullglob nocaseglob
done

step "4x install XFCE on X11"
install_xfce "$A"
if [[ ! $P/etc -ef $A/etc ]]; then
  install -Dm644 "$A/etc/pam.d/xfce4-screensaver" "$P/etc/pam.d/xfce4-screensaver"
fi

step "4d build and install local packages"
LOCAL_PKGS=(1password-cli 1password grok-bot cursor antigravity-ide antigravity bayouos-signin)
pac_install -S base-devel sudo
# system uid (<1000) so the 1password PKGBUILD does not list it in POLICY_OWNERS
inarch id bayoubuild >/dev/null 2>&1 && die "user bayoubuild already exists in the stratum"
inarch useradd -r -m -d /tmp/build/home -s /bin/bash bayoubuild
# temporary: lets makepkg -s install deps via pacman (removed in step 4g)
echo 'bayoubuild ALL=(root) NOPASSWD: /usr/bin/pacman' > "$A/etc/sudoers.d/99-bayoubuild"
chmod 440 "$A/etc/sudoers.d/99-bayoubuild"
rm -rf --one-file-system -- "$A/tmp/build/pkgs"; mkdir -p "$A/tmp/build"
for d in "${LOCAL_PKGS[@]}"; do
  [[ -f $REPO/distro/aur/$d/PKGBUILD ]] || die "missing $REPO/distro/aur/$d"
  cp -a "$REPO/distro/aur/$d" "$A/tmp/build/$d"
done
# Use the vendored Calamares build if the payload lacks the plugin SDK.
TEMP_CALAMARES=0
if ! inarch pacman -Q calamares >/dev/null 2>&1; then
  TEMP_CALAMARES=1
  calamares_src=$REPO/distro/aur/calamares
  cp -a "$calamares_src/calamares" "$A/tmp/build/calamares"
  cp "$calamares_src"/upstream/calamares-*.tar.gz "$A/tmp/build/calamares/"
  pac_install -S cmake
fi
fetch "$OP_KEY_URL" "$DL/1password.asc"
cp "$DL/1password.asc" "$A/tmp/build/1password.asc"
inarch chown -R bayoubuild: /tmp/build
asbuild() { chroot "$A" /usr/bin/env -i PATH=/usr/bin:/usr/sbin HOME=/tmp/build/home LANG=C.UTF-8 \
            /usr/bin/setpriv --reuid=bayoubuild --regid=bayoubuild --init-groups "$@"; }
asbuild gpg --batch --import /tmp/build/1password.asc
asbuild gpg --batch --with-colons --fingerprint | grep -q "^fpr:::::::::${OP_KEY_FPR}:" \
  || die "1Password key fingerprint mismatch"
log "1Password signing key fingerprint OK: $OP_KEY_FPR"
build_local_pkg() { # source dirname, package destination inside chroot
  log "makepkg $1"
  # shellcheck disable=SC2016  # Positional parameters belong to the build shell.
  asbuild /bin/sh -c 'cd "/tmp/build/$1" && PKGDEST=$2 exec makepkg -s --noconfirm --cleanbuild' sh "$1" "$2" \
    || die "makepkg failed for $1"
}
# Cross-check the pinned PKGBUILD digest against the signed apt index before makepkg.
bot_sha=$(bash "$REPO/distro/aur/grok-bot/signed-sha256.sh" "$EXP_GROKBOT") || die "cannot verify Grok Bot package index"
[[ $bot_sha =~ ^[0-9a-f]{64}$ ]] || die "invalid Grok Bot digest"
grep -qxF "sha256sums=('$bot_sha')" "$A/tmp/build/grok-bot/PKGBUILD" \
  || die "Grok Bot PKGBUILD sha256 does not match signed apt index ($bot_sha)"
if [[ $TEMP_CALAMARES == 1 ]]; then
  build_local_pkg calamares /tmp/build/calamares
  inarch pacman -U --noconfirm /tmp/build/calamares/calamares-3.4.2-2-x86_64.pkg.tar.zst
fi
BUILT=()
for d in "${LOCAL_PKGS[@]}"; do
  build_local_pkg "$d" /tmp/build/out
done
shopt -s nullglob
for f in "$A"/tmp/build/out/*.pkg.tar.*; do [[ $f == *.sig ]] || BUILT+=("/tmp/build/out/$(basename "$f")"); done
shopt -u nullglob
[[ ${#BUILT[@]} -ge ${#LOCAL_PKGS[@]} ]] || die "expected ${#LOCAL_PKGS[@]} built packages, got ${#BUILT[@]}"
inarch pacman -U --noconfirm "${BUILT[@]}"
if [[ $TEMP_CALAMARES == 1 ]]; then
  inarch pacman -R --noconfirm calamares
fi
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
rm -rf --one-file-system -- "$GH"
MANI_SUM=$(tr -d ' \n\t' < "$DL/claude-manifest.json" | grep -oE '"linux-x64":\{[^}]*\}' | grep -oE '"checksum":"[0-9a-f]{64}"' | grep -oE '[0-9a-f]{64}')
[[ $MANI_SUM == "$CLAUDE_SHA256" ]] || die "Claude manifest checksum ($MANI_SUM) != pin"
log "Claude Code manifest signature + checksum OK"

X=$WORK/ai-extract; rm -rf --one-file-system -- "$X"; mkdir -p "$X"/{codex,agy,cursor}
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
rm -rf --one-file-system -- "$AI"; install -d -m 755 "$AI"/{codex,claude,antigravity}
install -m 755 "$CODEX_BIN" "$AI/codex/codex"
install -m 755 "$DL/claude" "$AI/claude/claude"
install -m 755 "$X/agy/antigravity" "$AI/antigravity/antigravity"
cp -a "$X/cursor/dist-package" "$AI/cursor-agent"
chown -R 0:0 "$AI"
find "$AI" -type d -exec chmod 755 {} +
chmod -R go-w "$AI"
rm -rf --one-file-system -- "$X"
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
# BayouOS 19.8.3: system-wide AI coding CLIs live in /opt/ai-cli and are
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
rm -rf --one-file-system -- "$A/tmp/verifyhome"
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

step "4j Grok Build TUI and Agents Window"
GROK_VER=2.0.21
GROK_BIN=/opt/grok-build/agent-host-$GROK_VER
GROK_FILE=agent-host-$GROK_VER-linux-x86_64
# Digest of the uncompressed binary from https://x.ai/cli/unified/agent-host-2.0.21-linux-x86_64.sha256
GROK_SHA256=c2e1e0e9b2fdc73e22ca750b739661e937f235ae5813dd2c4549c350f55bc08a
GROK_URL=https://storage.googleapis.com/grok-build-public-artifacts/cli/unified/$GROK_FILE
if [[ -s $DL/$GROK_FILE.zst ]] || curl -fsSL --proto '=https' --retry 3 "$GROK_URL.zst" -o "$DL/$GROK_FILE.zst.part"; then
  if [[ ! -s $DL/$GROK_FILE.zst ]]; then mv "$DL/$GROK_FILE.zst.part" "$DL/$GROK_FILE.zst"; fi
  zstd -dc "$DL/$GROK_FILE.zst" > "$DL/$GROK_FILE"
else
  fetch "$GROK_URL.gz" "$DL/$GROK_FILE.gz"
  gzip -dc "$DL/$GROK_FILE.gz" > "$DL/$GROK_FILE"
fi
check_sum sha256 "$GROK_SHA256" "$DL/$GROK_FILE"
install -Dm755 "$DL/$GROK_FILE" "$A$GROK_BIN"
for R in "$A" "$P"; do
  in_root "$R" "$R/usr/local/bin" || continue
  ln -sfn "$GROK_BIN" "$R/usr/local/bin/grok"
  for name in agent gork; do
    link=$R/usr/local/bin/$name
    if [[ ! -e $link && ! -L $link && ! -e $R/usr/bin/$name && ! -L $R/usr/bin/$name ]]; then
      ln -s "$GROK_BIN" "$link"
    fi
  done
done

GROK_APP=Cursor-3.34.23-x86_64.AppImage
GROK_APP_SHA256=c8dfdc4907853182ad437cd9e4c0b1a4702e1e291005aefdf70fab76d1c894c5
fetch "https://downloads.cursor.com/production/33714e40ca193af7d35bce37ea8f21bc8f26ec32/linux/x64/$GROK_APP" "$DL/$GROK_APP"
check_sum sha256 "$GROK_APP_SHA256" "$DL/$GROK_APP"
GROK_DIR=$A/opt/grok-build-desktop
install -Dm755 "$DL/$GROK_APP" "$GROK_DIR/grok-build.AppImage"
( cd "$GROK_DIR" && ./grok-build.AppImage --appimage-extract >/dev/null )
[[ -x $GROK_DIR/squashfs-root/AppRun ]] || die "missing Grok Build AppRun"
# Extracted files may keep the build user's uid/gid: make the tree root-owned and not group/world writable.
chown -R 0:0 "$GROK_DIR/squashfs-root"
chmod -R go-w "$GROK_DIR/squashfs-root"
GROK_ICON=usr/share/icons/hicolor/256x256/apps/grok-build.png
install -Dm644 "$GROK_DIR/squashfs-root/co.anysphere.cursor.png" "$A/$GROK_ICON"
install -Dm644 "$ASSETS/grok-build.desktop" -t "$A/usr/share/applications"

step "4f sign-in + wallet"
SIGNIN_PKGS=()
for f in "${BUILT[@]}"; do
  [[ ${f##*/} == bayouos-signin-*.pkg.tar.* ]] && SIGNIN_PKGS+=("$A$f")
done
[[ ${#SIGNIN_PKGS[@]} == 1 ]] || die "expected one built bayouos-signin package"
log "installed $(inarch pacman -Q bayouos-signin)"
if ! inarch pacman -Q kwallet-pam >/dev/null; then
  pac_install -S kwallet-pam
fi
inarch pacman -Q kwallet-pam
[[ -f $A/usr/lib/security/pam_kwallet5.so ]] || die "kwallet-pam is missing pam_kwallet5.so in the Arch stratum"

signin_files=(usr/lib/bayouos "$WALLET_PAM" "$SIGNIN_MODULE")
bsdtar -xpf "${SIGNIN_PKGS[0]}" -C "$L" "${signin_files[@]}" "$SIGNIN_CONF" usr/share/bayouos \
  || die "could not extract bayouos-signin into the live rootfs"
set_mode_if 4755 0:0 "$L/$PIN_HELPER"
if [[ ! -L $P/usr && ! $P/usr -ef $A/usr ]]; then
  bsdtar -xpf "${SIGNIN_PKGS[0]}" -C "$P" "${signin_files[@]}" \
    || die "could not extract bayouos-signin into the payload /usr"
  set_mode_if 4755 0:0 "$P/$PIN_HELPER"
fi
for R in "$A" "$P" "$L"; do
  [[ $R == "$P" && -L $P/usr ]] && continue
  [[ -f $R/$PIN_HELPER && ! -L $R/$PIN_HELPER && $(stat -c '%a %u:%g' "$R/$PIN_HELPER") == "4755 0:0" ]] \
    || die "expected root:root 4755 on $R/$PIN_HELPER"
  [[ -x $R/$SIGNIN_APPLY && -f $R/$WALLET_PAM && -f $R/$SIGNIN_MODULE/module.desc && -f $R/$SIGNIN_PLUGIN ]] \
    || die "incomplete bayouos-signin files in $R"
done

inlive() { chroot "$L" /usr/bin/env -i PATH=/usr/bin:/usr/sbin LANG=C "$@"; }
if live_calamares=$(inlive pacman -Q calamares 2>/dev/null); then
  [[ $live_calamares =~ ^calamares[[:space:]]+([0-9]+:)?3\.4\.[0-9]+ ]] \
    || die "expected live Calamares 3.4.x, got $live_calamares"
else
  # the live rootfs may carry no pacman db: fall back to the files themselves
  [[ -x $L/usr/bin/calamares && -d $L/usr/lib/calamares/modules/usersq ]] \
    || die "cannot determine the live Calamares version (no pacman db, no calamares files)"
  live_calamares="calamares (pacman db entry unavailable; modules present)"
  log "WARNING: live rootfs has no pacman db entry for calamares; assuming the 3.4.x build shipped in 19.8"
fi
compgen -G "$L/usr/lib/libQt6Core.so*" >/dev/null || die "live Calamares has no Qt6 Core library"
for f in "$PIN_HELPER" "$WALLET_PAM" "$SIGNIN_PLUGIN"; do
  deps=$(inlive ldd -r "/$f" 2>&1) || die "live dependency check failed for /$f: $deps"
  if grep -Eq 'not found|undefined symbol' <<<"$deps"; then
    die "unresolved live dependencies for /$f: $deps"
  fi
  if [[ $f == "$SIGNIN_PLUGIN" ]]; then
    grep -qE 'libQt6Core\.so.* => /' <<<"$deps" \
      || die "bayousignin plugin Qt major does not match live Qt6"
  fi
done
log "$live_calamares, Qt6 and bayouos-signin dependencies verified in live rootfs"

LIVE_TREE=$REPO/distro/archlive/airootfs
install -D -o 0 -g 0 -m 644 "$LIVE_TREE/$WALLET_CONFIG" "$L/$WALLET_CONFIG"
install -D -o 0 -g 0 -m 755 "$LIVE_TREE/$WALLET_SCRIPT" "$L/$WALLET_SCRIPT"
settings_log=$(signin_settings patch "$L/$CALAMARES_SETTINGS") || die "could not patch live Calamares settings"
[[ -z $settings_log ]] || log "$settings_log"
rm -f "$L/$OLD_WALLET_CONFIG" "$L/$OLD_WALLET_SCRIPT"
install -D -o 0 -g 0 -m 644 "$L/usr/share/bayouos/kwalletrc.live" "$L/etc/xdg/kwalletrc"

# Keep the enabled defaults in sync with bayouos-wallet-config.sh.
WALLET_DEFAULTS=$WORK/kwalletrc.enabled
printf '%s\n' '[Wallet]' 'Enabled=true' 'First Use=false' 'Default Wallet=kdewallet' \
  'Close When Idle=false' 'Leave Open=true' 'Prompt on Open=false' '' \
  '[org.freedesktop.secrets]' 'apiEnabled=true' > "$WALLET_DEFAULTS"
for R in "$A" "$P"; do
  [[ $R == "$P" && $P/etc -ef $A/etc ]] && continue
  for f in xdg/kwalletrc skel/.config/kwalletrc; do
    install -D -o 0 -g 0 -m 644 "$WALLET_DEFAULTS" "$R/etc/$f"
  done
  install -d -m 755 "$R/etc/bayouos" "$R/etc/pam.d"
  printf 'password\n' > "$R/etc/bayouos/signin-mode"
  chmod 644 "$R/etc/bayouos/signin-mode"
  if [[ $R != "$A" ]]; then
    install -Dm644 "$A/etc/pam.d/lightdm" "$R/etc/pam.d/lightdm"
  fi
  if ! kwallet_auth_ok "$R/etc/pam.d/lightdm" || ! kwallet_session_ok "$R/etc/pam.d/lightdm"; then
    die "missing stock LightDM wallet rules in $R"
  fi
  "$A/$SIGNIN_APPLY" "$R/etc" || die "could not apply password-mode PAM settings to $R/etc"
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
rm -rf --one-file-system -- "$GH"
log "chatgpt-bin sha256 + signature OK (key $CHATGPT_KEY_FPR)"
mkdir -p "$A/tmp/chatgpt"
cp "$DL/$CHATGPT_PKG" "$DL/$CHATGPT_PKG.sig" "$DL/openai-repository-signing-key.gpg" "$A/tmp/chatgpt/"
inarch pacman-key --add /tmp/chatgpt/openai-repository-signing-key.gpg
inarch pacman-key --lsign-key "$CHATGPT_KEY_FPR"
inarch pacman -U --noconfirm "/tmp/chatgpt/$CHATGPT_PKG"
rm -rf --one-file-system -- "$A/tmp/chatgpt"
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
  case ${pkg,,} in *tailscale*|*jellyfin*|muse-for-linux) continue ;; esac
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

step "4n Muse for Linux (muse-for-linux $EXP_MUSE)"
[[ -f $REPO/distro/aur/muse-for-linux/PKGBUILD ]] || die "missing $REPO/distro/aur/muse-for-linux"
rm -rf --one-file-system -- "$A/tmp/build/muse-for-linux" "$A/tmp/build/muse-out"
cp -a "$REPO/distro/aur/muse-for-linux" "$A/tmp/build/muse-for-linux"
inarch chown -R bayoubuild: /tmp/build/muse-for-linux
build_local_pkg muse-for-linux /tmp/build/muse-out
MUSE_BUILT=()
shopt -s nullglob
for f in "$A"/tmp/build/muse-out/*.pkg.tar.*; do [[ $f == *.sig ]] || MUSE_BUILT+=("/tmp/build/muse-out/$(basename "$f")"); done
shopt -u nullglob
[[ ${#MUSE_BUILT[@]} == 1 ]] || die "expected 1 built muse-for-linux package, got ${#MUSE_BUILT[@]}"
inarch pacman -U --noconfirm "${MUSE_BUILT[@]}"
got=$(inarch pacman -Q muse-for-linux | awk '{print $2}')
[[ ${got%-*} == "$EXP_MUSE" ]] || die "muse-for-linux version $got != $EXP_MUSE"
log "installed muse-for-linux $got"

step "4p remove Plasma and the old login manager"
# Protect packages that may have been installed as dependencies in the base ISO.
KEEP_PKGS=(kwallet kwallet-pam kdeconnect)
inarch pacman -D --asexplicit "${KEEP_PKGS[@]}" "${XFCE_PKGS[@]}"
# The 19.8 payload already has known db issues (waydroid entry name, semver without nodejs);
# record them so only dependencies broken by this removal fail the build.
dk_missing() { "$@" pacman -Dk 2>&1 | grep -E "^error: missing " | sort -u || true; }
dk_missing inarch > "$WORK/dk-baseline.txt"
remove=()
for pkg in "${REMOVE_PKGS[@]}"; do
  if inarch pacman -Q "$pkg" >/dev/null 2>&1; then remove+=("$pkg"); fi
done
if (( ${#remove[@]} )); then
  # The old global theme owns the wallpaper used by XFCE and the greeter.
  cp "$A/$WALLPAPER" "$WORK/bayouos-wallpaper.webp"
  inarch pacman -Rns --noconfirm "${remove[@]}" || die "desktop removal failed; see pacman errors above"
  install -Dm644 "$WORK/bayouos-wallpaper.webp" "$A/$WALLPAPER"
fi
dk_new=$(comm -13 "$WORK/dk-baseline.txt" <(dk_missing inarch))
[[ -z $dk_new ]] || die "desktop removal broke dependencies: $dk_new"
for name in "${OLD_AUTOSTART[@]}"; do
  rm -f "$A/etc/xdg/autostart/$name.desktop"
done

step "4g clean the chroot"
rm -f "$A/etc/sudoers.d/99-bayoubuild"
kill_chroot_procs
inarch userdel -r bayoubuild 2>/dev/null || inarch userdel bayoubuild
rm -rf --one-file-system -- "$A/tmp/build"
find "$A/var/cache/pacman/pkg" -maxdepth 1 -type f ! -iname '*tailscale*' ! -iname '*jellyfin*' -delete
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
# shellcheck disable=SC2016  # dpkg-query expands the field name.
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
# These changes are required even with FILES overrides or an uncommitted checkout.
LOGIN_FILES=(etc/calamares/modules/{displaymanager,services-systemd,shellprocess-etcmirror,shellprocess-passwdmerge}.conf
  usr/local/share/bayouos/calamares/bayouos-{etc-mirror,passwdmerge}.sh "$PROFILE" "$PROFILE_UNIT")
rm -f "$L/etc/calamares/modules/shellprocess-sddmtheme.conf" \
  "$L/usr/local/share/bayouos/calamares/bayouos-sddmtheme.sh"
for rel in "${LIVE_FILES[@]}" "${LOGIN_FILES[@]}"; do
  [[ -n $rel ]] || continue
  if grep -qiE 'tailscale|jellyfin' <<<"$rel"; then log "skip (protected): $rel"; continue; fi
  [[ $rel == "$OLD_WALLET_CONFIG" || $rel == "$OLD_WALLET_SCRIPT" ]] && continue
  src=$LIVE_TREE/$rel
  if [[ $src == "$LIVE_TREE/$CALAMARES_SETTINGS" || $src -ef $LIVE_TREE/$CALAMARES_SETTINGS ]]; then
    log "skip (patched in place): $rel"; continue
  fi
  [[ -f $src ]] || { log "skip (not in repo): $rel"; continue; }
  mode=644
  [[ -x $src || $rel == *.sh ]] && mode=755
  install -D -o 0 -g 0 -m "$mode" "$src" "$L/$rel"
  log "copied $rel (mode $mode)"
done
step "5a desktop defaults and live plasma cleanup"
desktop_files "$A"
desktop_defaults "$A" "$A"
desktop_defaults "$P" "$A"
# Live session is bare Xorg + Calamares as root (no display manager or live user).
remove_plasma_sessions "$L"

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
rm -rf --one-file-system -- "$P"
rm -f "$SFS"
# shellcheck disable=SC2086
mksquashfs "$L" "$SFS" $LIVE_OPTS -noappend -xattrs -no-progress
rm -rf --one-file-system -- "$L"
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
rm -rf --one-file-system -- "$T"

# ================================================================ STEP 8
step "8 verify without booting"
V=$OUT/VERIFY.txt; : > "$V"
vlog() { echo "$*" | tee -a "$V"; }
fail=0
mount -o loop,ro "$NEW_ISO" "$MNT/iso"
CHROOT_MOUNTS+=("$MNT/iso")
NSFS=$(find "$MNT/iso" -name airootfs.sfs | head -n1)
( cd "$(dirname "$NSFS")" && sha512sum -c airootfs.sha512 ) >>"$V" 2>&1 || { vlog "FAIL airootfs.sha512"; fail=1; }
mount -o loop,ro "$NSFS" "$MNT/live"
CHROOT_MOUNTS+=("$MNT/live")
mount -o loop,ro "$MNT/live/usr/local/share/bayouos/bayouos-root.sfs" "$MNT/payload"
CHROOT_MOUNTS+=("$MNT/payload")
VP=$MNT/payload
VA=$VP/bedrock/strata/arch
VL=$MNT/live
vlog "BayouOS $NEW_VERSION verification $(date -u +%FT%TZ)"
vlog "ISO sha256: $(sha256sum "$NEW_ISO" | awk '{print $1}')"
vlog "volume id: $NEW_VOLID"
chk_mode() { # path want
  local s; s=$(stat -c '%a %u:%g' "$1" 2>/dev/null || echo missing)
  if [[ $s == "$2" ]]; then vlog "OK   $s ${1#"$MNT"/}"; else vlog "FAIL $s (want $2) ${1#"$MNT"/}"; fail=1; fi
}
vassert() { # label command...
  local label=$1; shift
  if "$@" >>"$V" 2>&1; then vlog "PASS $label"; else vlog "FAIL $label"; fail=1; fi
}
vassert "arch XFCE packages" chroot "$VA" /usr/bin/pacman -Q "${XFCE_PKGS[@]}"
vassert "arch retained packages" chroot "$VA" /usr/bin/pacman -Q "${KEEP_PKGS[@]}" "${LOCAL_PKGS[@]}" chatgpt-bin muse-for-linux
vassert "arch no new missing dependencies" test -z "$(comm -13 "$WORK/dk-baseline.txt" <(dk_missing chroot "$VA"))"
for pkg in "${REMOVE_PKGS[@]}"; do
  if chroot "$VA" /usr/bin/pacman -Q "$pkg" >/dev/null 2>&1; then
    vlog "FAIL $pkg still installed"; fail=1
  fi
done
for name in "${OLD_AUTOSTART[@]}"; do
  vassert "removed autostart $name" test ! -e "$VA/etc/xdg/autostart/$name.desktop"
done
for rel in "${LOGIN_FILES[@]}"; do
  vassert "live $rel" cmp "$LIVE_TREE/$rel" "$VL/$rel"
done
vassert "arch KDE Connect indicator" cmp "$ASSETS/autostart/kdeconnect-indicator-xfce.desktop" \
  "$VA/etc/xdg/autostart/kdeconnect-indicator-xfce.desktop"
vassert "arch profile selector" cmp "$LIVE_TREE/$PROFILE" "$VA/$PROFILE"
vassert "arch LightDM service" test -s "$VA/usr/lib/systemd/system/lightdm.service"
for f in passwd group; do
  vassert "arch LightDM $f" grep -q '^lightdm:' "$VA/etc/$f"
done
for f in "${PLASMA_SESSIONS[@]}"; do
  vassert "arch removed $f" test ! -e "$VA/usr/share/$f"
  vassert "arch no symlink $f" test ! -L "$VA/usr/share/$f"
  vassert "live removed $f" test ! -e "$VL/usr/share/$f"
  vassert "live no symlink $f" test ! -L "$VL/usr/share/$f"
done
for f in xsessions/xfce.desktop themes/ChromeOS-Dark/index.theme xgreeters/lightdm-gtk-greeter.desktop \
         icons/{Tela,Tela-dark,Tela-light}/index.theme; do
  vassert "arch $f" test -s "$VA/usr/share/$f"
done
vassert "arch wallpaper" test -s "$VA/$WALLPAPER"
vassert "arch default backdrop" test "$(readlink "$VA/usr/share/backgrounds/xfce/xfce-x.svg")" = "/$WALLPAPER"
for root in "$VA" "$VP"; do
  label=${root#"$MNT"/}
  skel=$root/etc/skel/.config
  vassert "$label LightDM enabled" test "$(readlink "$root/$DM_LINK")" = /usr/lib/systemd/system/lightdm.service
  vassert "$label profile unit" cmp "$LIVE_TREE/$PROFILE_UNIT" "$root/$PROFILE_UNIT"
  vassert "$label LightDM seat" cmp "$ASSETS/50-bayouos.conf" "$root/etc/lightdm/lightdm.conf.d/50-bayouos.conf"
  vassert "$label GTK greeter" cmp "$ASSETS/lightdm-gtk-greeter.conf" "$root/etc/lightdm/lightdm-gtk-greeter.conf"
  vassert "$label no kdeglobals" test ! -e "$skel/kdeglobals"
  vassert "$label MIME defaults" cmp "$ASSETS/mimeapps.list" "$skel/mimeapps.list"
  vassert "$label XFCE helpers" cmp "$ASSETS/helpers.rc" "$skel/xfce4/helpers.rc"
  for f in "$ASSETS"/xfconf/*.xml; do
    vassert "$label ${f##*/}" cmp "$f" "$skel/$XFCONF/${f##*/}"
  done
  for f in "$ASSETS"/panel/launcher-{13..16}/*.desktop; do
    vassert "$label ${f##*/}" cmp "$f" "$skel/xfce4/${f#"$ASSETS"/}"
  done
  vassert "$label XDG wallpaper" cmp "$ASSETS/xfconf/xfce4-desktop.xml" "$root/etc/xdg/$XFCONF/xfce4-desktop.xml"
  vassert "$label sanitized XFCE defaults" clean_defaults "$skel/xfce4" "$skel/mimeapps.list" "$root/etc/xdg/$XFCONF/xfce4-desktop.xml"
  if [[ $root != "$VA" ]]; then
    vassert "$label release" grep -Fx "BAYOUOS_PATCH_VERSION=$NEW_VERSION" "$root/etc/bayouos-release-patch"
  fi
done
vassert "live release" grep -Fx "BAYOUOS_PATCH_VERSION=$NEW_VERSION" "$VL/etc/bayouos-release-patch"
for bin in /usr/bin/{grok-bot,cursor,antigravity-app,antigravity-ide,1password,op,chatgpt,muse-for-linux,kdeconnect-indicator} \
           /usr/local/bin/{codex,claude,agy,cursor-agent,grok}; do
  vassert "arch executable $bin" chroot "$VA" /usr/bin/test -x "$bin"
done
vassert "arch Grok Bot autostart" cmp "$ASSETS/autostart/grok-bot-xfce.desktop" "$VA/etc/xdg/autostart/grok-bot-xfce.desktop"
vlog "Grok Bot $EXP_GROKBOT signed package SHA256: $bot_sha"
vassert "Grok Bot XFCE autostart" cmp "$ASSETS/autostart/grok-bot-xfce.desktop" "$VP/etc/xdg/autostart/grok-bot-xfce.desktop"
chk_mode "$VA/usr/local/bin/grok-bot-keepalive" "755 0:0"
chk_mode "$VA$GROK_BIN" "755 0:0"
vassert "grok link" test "$(readlink "$VA/usr/local/bin/grok")" = "$GROK_BIN"
vassert "Grok Build TUI SHA256" cmp "$DL/$GROK_FILE" "$VA$GROK_BIN"
grok_home=$(mktemp -d "$WORK/grok-verify.XXXXXX")
if version=$(timeout 30 env -i HOME="$grok_home" PATH=/usr/bin:/bin "$VA$GROK_BIN" --version 2>&1); then
  vassert "Grok Build $GROK_VER" grep -F "$GROK_VER" <<<"$version"
else
  rc=$?
  if [[ $rc == 126 || $rc == 127 ]]; then
    vlog "Grok TUI cannot execute on host, checked installed binary against verified download"
  else
    vlog "FAIL Grok TUI --version ($rc): $version"; fail=1
  fi
fi
rm -rf --one-file-system -- "$grok_home"
chk_mode "$VA/opt/grok-build-desktop/grok-build.AppImage" "755 0:0"
vassert "Grok Build FUSE" chroot "$VA" /usr/bin/pacman -Q fuse2
vassert "Grok Build AppRun" test -x "$VA/opt/grok-build-desktop/squashfs-root/AppRun"
vassert "Grok Build icon" test -s "$VA/$GROK_ICON"
vassert "Grok Build launcher" cmp "$ASSETS/grok-build.desktop" "$VA/usr/share/applications/grok-build.desktop"
LOCALDB=$VA/var/lib/pacman/local
if [[ -n $(find "$LOCALDB" -maxdepth 1 -iname 'bitwarden*' -print -quit) ]]; then vlog "FAIL bitwarden package still installed"; fail=1; else vlog "OK   no bitwarden packages"; fi
for f in usr/bin/bw usr/bin/bitwarden-desktop opt/Bitwarden; do
  for root in "$VA" "$MNT/payload"; do [[ -e $root/$f ]] && { vlog "FAIL leftover $root/$f"; fail=1; }; done
done
for pv in "1password-$EXP_1PASSWORD" "1password-cli-$EXP_OPCLI" "grok-bot-$EXP_GROKBOT" \
          "cursor-$EXP_CURSOR" "antigravity-ide-$EXP_AGIDE" "antigravity-$EXP_AGAPP" \
          "muse-for-linux-$EXP_MUSE"; do
  if compgen -G "$LOCALDB/$pv-*" >/dev/null; then vlog "OK   $(basename "$(compgen -G "$LOCALDB/$pv-*" | head -n1)")"; else vlog "FAIL $pv not installed"; fail=1; fi
done
if [[ -d $LOCALDB/chatgpt-bin-$CHATGPT_VER ]]; then vlog "OK   chatgpt-bin-$CHATGPT_VER"; else vlog "FAIL chatgpt-bin $CHATGPT_VER not installed"; fail=1; fi
if grep -qxF 'Include = /etc/pacman.d/openai-chatgpt.conf' "$VA/etc/pacman.conf" && [[ -f $VA/etc/pacman.d/openai-chatgpt.conf ]]; then
  vlog "OK   [openai-chatgpt] repo registered"
else vlog "FAIL [openai-chatgpt] repo not registered"; fail=1; fi
VD=$MNT/payload/bedrock/strata/debian
vassert "Claude desktop executable" test -x "$VD/usr/bin/claude-desktop"
cdv=$(awk -v RS= '/(^|\n)Package: claude-desktop\n/ && /\nStatus: install ok installed/' "$VD/var/lib/dpkg/status" 2>/dev/null \
      | sed -n 's/^Version: //p' | head -n1)
if [[ $cdv == "$CLAUDE_DESKTOP_VER" ]]; then vlog "OK   claude-desktop $cdv (Debian stratum)"; else vlog "FAIL claude-desktop '$cdv' != $CLAUDE_DESKTOP_VER"; fail=1; fi
if [[ -f $VD/etc/apt/sources.list.d/claude-desktop.list && -f $VD/usr/share/keyrings/claude-desktop-archive-keyring.asc ]]; then
  vlog "OK   claude-desktop apt source + keyring"
else
  vlog "FAIL claude-desktop apt source/keyring missing"; fail=1
fi
# Launch checks (read-only squashfs mounts; HOME=/nonexistent leaves no files in the image)
if chatgpt_out=$(timeout 60 chroot "$VA" /usr/bin/env -i HOME=/nonexistent PATH=/usr/bin:/bin /usr/bin/chatgpt --version </dev/null 2>&1) \
   && grep -qF -- "${CHATGPT_VER%-*}" <<<"$chatgpt_out"; then
  vlog "PASS chatgpt --version ($(head -n1 <<<"$chatgpt_out"))"
else
  vlog "FAIL chatgpt --version (want ${CHATGPT_VER%-*}): $chatgpt_out"; fail=1
fi
if claude_out=$(timeout 60 chroot "$VD" /usr/bin/env -i HOME=/nonexistent PATH=/usr/bin:/bin /usr/bin/claude-desktop --version </dev/null 2>/dev/null) \
   && grep -qF -- "$CLAUDE_DESKTOP_VER" <<<"$claude_out"; then
  vlog "PASS claude-desktop --version ($(head -n1 <<<"$claude_out"))"
else
  vlog "FAIL claude-desktop --version (want $CLAUDE_DESKTOP_VER): $claude_out"; fail=1
fi
if electron_out=$(timeout 60 chroot "$VA" /usr/bin/env -i HOME=/nonexistent PATH=/usr/bin:/bin /usr/bin/electron --version </dev/null 2>&1) \
   && [[ -n $electron_out ]]; then
  vlog "PASS electron --version ($(head -n1 <<<"$electron_out"))"
else
  vlog "FAIL electron --version: $electron_out"; fail=1
fi
vassert "muse-for-linux launcher" test -x "$VA/usr/bin/muse-for-linux"
vassert "muse-for-linux main.js" test -f "$VA/usr/lib/muse-for-linux/src/main.js"
vassert "muse-for-linux desktop" test -f "$VA/usr/share/applications/muse-for-linux.desktop"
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
desk_ok muse-for-linux  "$VA" muse-for-linux.desktop
shopt -u nocaseglob
vlog "--- Muse removed during patching ---"
if [[ -s $MUSE_LIST ]]; then tee -a "$V" < "$MUSE_LIST"; else vlog "(nothing matched)"; fi
left=$(muse_scan list "$MNT/payload" "$VA" "$VD" "$MNT/live")
if [[ -z $left ]]; then vlog "OK   no Muse left"; else vlog "FAIL Muse leftovers:"; vlog "$left"; fail=1; fi
if [[ -n $(find "$LOCALDB" -maxdepth 1 -iname 'muse[-_.]*' ! -iname 'muse-for-linux-*' -print -quit) ]]; then vlog "FAIL muse package still installed"; fail=1; fi
left=$(nologin_scan "$MNT/payload" "$VA" "$VD" "$MNT/live")
if [[ -z $left ]]; then vlog "OK   no app logins/state in /root or /etc/skel"; else vlog "FAIL app state baked in:"; vlog "$left"; fail=1; fi
for b in codex/codex claude/claude antigravity/antigravity cursor-agent/cursor-agent; do
  if [[ -x $VA/opt/ai-cli/$b ]]; then vlog "OK   /opt/ai-cli/$b"; else vlog "FAIL /opt/ai-cli/$b"; fail=1; fi
done

for root in "$VA" "$VP" "$VL"; do
  [[ $root == "$VP" && -L $VP/usr ]] && continue
  chk_mode "$root/$PIN_HELPER" "4755 0:0"
  for f in "$WALLET_PAM" "$SIGNIN_MODULE/module.desc" "$SIGNIN_PLUGIN"; do
    vassert "${root#"$MNT"/}/$f" test -f "$root/$f"
  done
  vassert "${root#"$MNT"/}/$SIGNIN_APPLY is executable" test -x "$root/$SIGNIN_APPLY"
  vassert "${root#"$MNT"/}/$SIGNIN_APPLY syntax" sh -n "$root/$SIGNIN_APPLY"
done
vassert "live bayousignin module config" test -f "$VL/$SIGNIN_CONF"
vassert "live walletconfig module config" test -f "$VL/$WALLET_CONFIG"
chk_mode "$VL/$WALLET_SCRIPT" "755 0:0"
vassert "live wallet-config script syntax" sh -n "$VL/$WALLET_SCRIPT"
vassert "live Calamares sign-in and wallet sequence" signin_settings verify "$VL/$CALAMARES_SETTINGS"
vassert "live obsolete wallet script removed" test ! -e "$VL/$OLD_WALLET_SCRIPT"
vassert "live obsolete wallet module config removed" test ! -e "$VL/$OLD_WALLET_CONFIG"
vassert "live wallet disabled" cmp -s "$VL/etc/xdg/kwalletrc" <(printf '[Wallet]\nEnabled=false\n')
vassert "Arch stratum pam_kwallet5.so" test -f "$VA/usr/lib/security/pam_kwallet5.so"
vassert "Arch stratum kwallet-pam package" compgen -G "$LOCALDB/kwallet-pam-*"
for root in "$VA" "$VP"; do
  [[ $root == "$VP" && $VP/etc -ef $VA/etc ]] && continue
  for f in xdg/kwalletrc skel/.config/kwalletrc; do
    vassert "${root#"$MNT"/}/etc/$f enabled defaults" cmp -s "$root/etc/$f" "$WALLET_DEFAULTS"
  done
  chk_mode "$root/etc/bayouos/signin-mode" "644 0:0"
  vassert "${root#"$MNT"/} defaults to password mode" cmp -s "$root/etc/bayouos/signin-mode" <(printf 'password\n')
  vassert "LightDM wallet auth" kwallet_auth_ok "$root/etc/pam.d/lightdm"
  vassert "LightDM wallet session" kwallet_session_ok "$root/etc/pam.d/lightdm"
  vassert "XFCE lock screen PAM" test -s "$root/etc/pam.d/xfce4-screensaver"
done

check_signin_mode() { # mode test-root
  local mode=$1 test_root=$2 svc want
  printf '%s\n' "$mode" > "$test_root/etc/bayouos/signin-mode" || return 1
  "$VA/$SIGNIN_APPLY" "$test_root/etc" || return 1
  for svc in lightdm xfce4-screensaver sudo polkit-1; do
    want=0
    if [[ $mode == pin || ( $mode == both && ( $svc == lightdm || $svc == xfce4-screensaver ) ) ]]; then want=1; fi
    if grep -qs '# bayouos-signin$' "$test_root/etc/pam.d/$svc"; then
      [[ $want == 0 ]] || continue
      echo "$mode: unexpected BayouOS PAM rules in $svc"
    else
      [[ $want == 1 ]] || continue
      echo "$mode: missing BayouOS PAM rules in $svc"
    fi
    return 1
  done
  cp -a "$test_root/etc/pam.d" "$test_root/pam.before" || return 1
  "$VA/$SIGNIN_APPLY" "$test_root/etc" && diff -r "$test_root/pam.before" "$test_root/etc/pam.d"
  local rc=$?
  rm -rf --one-file-system -- "$test_root/pam.before"
  return "$rc"
}
SIGNIN_TEST=$(mktemp -d "$WORK/signin-verify.XXXXXX")
cp -a "$VA/etc" "$SIGNIN_TEST/etc"
mkdir -p "$SIGNIN_TEST/usr/lib"
cp -a "$VA/usr/lib/pam.d" "$SIGNIN_TEST/usr/lib/"
for mode in password pin both password; do
  vassert "bayouos-signin-apply $mode mode and idempotency" check_signin_mode "$mode" "$SIGNIN_TEST"
done
rm -rf --one-file-system -- "$SIGNIN_TEST"

# Recheck the lock-screen fix on the finished images after all sign-in checks.
for root in "$VA" "$VL"; do
  found=0
  for p in usr/bin/unix_chkpwd usr/sbin/unix_chkpwd; do
    if [[ -f $root/$p && ! -L $root/$p ]]; then
      chk_mode "$root/$p" "4755 0:0"
      found=1
    fi
  done
  vassert "${root#"$MNT"/} unix_chkpwd present" test "$found" = 1
done
vlog "pins: codex $CODEX_VER, claude $CLAUDE_VER, antigravity $AGY_VER, cursor-agent $CURSOR_VER"
vlog "desktop apps: cursor $EXP_CURSOR, antigravity-ide $EXP_AGIDE, antigravity $EXP_AGAPP, chatgpt-bin $CHATGPT_VER, claude-desktop $CLAUDE_DESKTOP_VER, muse-for-linux $EXP_MUSE"
unmount_work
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
