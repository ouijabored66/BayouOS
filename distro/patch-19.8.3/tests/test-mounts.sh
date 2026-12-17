#!/usr/bin/env bash
set -euo pipefail
if [[ ${1:-} != --inside ]]; then
  exec unshare -rm --propagation slave bash "$0" --inside
fi
# shellcheck source=../patch-iso.sh
source "$(dirname "$0")/../patch-iso.sh"

# Some containers have /run on the root filesystem.
mountpoint -q /run || mount --bind /run /run
host_mounts() { awk '$5 ~ /^\/(dev|proc|sys|run)$/' /proc/self/mountinfo; }
dev_entries() { find /dev -maxdepth 1 -printf '%i %f\n' | sort; }
before=$(host_mounts)
devices=$(dev_entries)
WORK=$(mktemp -d /tmp/bayou-work.XXXXXXXX)
mkdir "$WORK/root" "$WORK/extra"
assert_clean() {
  if grep -Fq " $WORK/" /proc/self/mountinfo; then die "mounts remain"; fi
  [[ $(host_mounts) == "$before" && $(dev_entries) == "$devices" ]] || die "host changed"
}

set +e
(
  set -e
  trap cleanup EXIT
  mount_chroot "$WORK/root"
  mount --bind /run "$WORK/extra" # deliberately unrecorded
  touch "$WORK/ready"
  exit 1
)
rc=$?
set -e
[[ $rc == 1 && -f $WORK/ready ]] || die "failed to simulate exit"
assert_clean

mount_chroot "$WORK/root"
mkdir "$WORK/extra/with space"
mount --rbind /dev "$WORK/extra/with space"
"$SCRIPT_DIR/clean-workdir.sh" "$WORK"
[[ ! -e $WORK ]] || die "workdir remains"
assert_clean
echo "PASS: failure cleanup, leftover binds and host mounts"
