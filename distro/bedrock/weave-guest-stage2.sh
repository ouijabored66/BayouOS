#!/bin/sh
# BayouOS install payload, stage 2: weave Bedrock into the target
# disk. Runs as root INSIDE the build VM booted FROM the target disk
# itself (direct kernel boot: target vmlinuz + initramfs, root=/dev/vda1).
# Thin wrapper: the M0-proven hijack-and-fetch.sh does the work, then
# the VM powers off for stage 3 (squash + pickup).
set -u

fail() { echo "weave-stage2: $*" >&2; exit 1; }

sh /root/hijack-and-fetch.sh /root/bedrock-linux-0.7.31-x86_64.sh \
  || fail hijack-and-fetch

[ -x /bedrock/bin/brl ] || fail "no brl after hijack"
[ -d /bedrock/strata/debian ] || fail "no debian stratum after fetch"

echo "WEAVE-STAGE2-DONE"
