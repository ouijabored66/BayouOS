#!/bin/sh
# BayouOS install step: verify + finalize the pre-woven Bedrock tree
# in the target. Runs chrooted (target / = / here).
#
# The payload squashfs was woven at image time (pacstrap + hijack +
# `brl fetch debian` sid, M0-proven). This step only re-applies the
# M0 permission fixups and checks the weave landed intact.
set -u

fail() { echo "bayouos-bedrock-finalize: $*" >&2; exit 1; }

BUNDLE=$(realpath /etc/ca-certificates/extracted/tls-ca-bundle.pem 2>/dev/null || true)
if [ -n "$BUNDLE" ] && [ -f "$BUNDLE" ]; then
  chown root:root "$BUNDLE" || fail "CA bundle chown"
  chmod 644 "$BUNDLE" || fail "CA bundle chmod"
  echo "CA bundle perms fixed: $BUNDLE"
else
  echo "no CA bundle at the M0 path; skipping perm fix"
fi

[ -x /bedrock/bin/brl ] || fail "brl missing in target"
[ -d /bedrock/strata/arch ] || fail "arch stratum missing in target"
[ -d /bedrock/strata/debian ] || fail "debian stratum missing in target"
[ -L /sbin/init ] || [ -x /sbin/init ] || fail "/sbin/init missing in target"
echo "Bedrock tree present: arch + debian strata, /sbin/init ok"

# Must run without Bedrock init as pid 1 (first boot enables debian;
# M0 stage 4). Presence + executability is all we assert here.
/bedrock/bin/brl --version >/dev/null 2>&1 \
  && echo "brl executes" \
  || echo "brl --version nonzero pre-boot (non-fatal, M0 stage 3 behaviour)"
