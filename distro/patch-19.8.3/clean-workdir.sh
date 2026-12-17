#!/usr/bin/env bash
# Also sourced by patch-iso.sh. Only detach descendants of a canonical workdir.
sweep_mounts() {
  [[ $1 == /* && $1 != / ]] || return 1
  python3 - "$1" <<'PY'
import os, re, subprocess, sys

prefix = os.fsencode(sys.argv[1]) + b"/"

def mounts():
    with open("/proc/self/mountinfo", "rb") as info:
        for line in info:
            path = re.sub(rb"\\([0-7]{3})", lambda m: bytes([int(m[1], 8)]), line.split()[4])
            if path.startswith(prefix):
                yield path

# Locked submounts may only disappear when their parent is detached.
paths = sorted(mounts(), key=len, reverse=True)
# Isolate old shared bind trees before detaching any children.
for path in reversed(paths):
    subprocess.run(["mount", "--make-rslave", "--", path], check=True)
for path in paths:
    subprocess.run(["umount", "-i", "-l", "-c", "--", path], stderr=subprocess.DEVNULL)
for path in mounts():
    sys.exit(f"Mount still present: {os.fsdecode(path)}")
PY
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  set -euo pipefail
  [[ $# == 1 && -n $1 ]] || { echo "usage: $0 <workdir>" >&2; exit 1; }
  IFS= read -r -d "" dir < <(realpath -ze -- "$1")
  if [[ ! -d $dir || $dir == / || $dir -ef ${HOME:-/} || ${dir##*/} != *work* ]] ||
     mountpoint -q -- "$dir"; then
    echo "Refusing to delete $dir" >&2
    exit 1
  fi
  sweep_mounts "$dir"
  rm -rf --one-file-system -- "$dir"
fi
