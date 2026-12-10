#!/bin/sh
# BayouOS install step: verify + finalize the pre-woven Bedrock tree
# in the target. Runs chrooted (target / = / here).
#
# The payload squashfs was woven at image time (pacstrap + hijack +
# `brl fetch debian` sid, M0-proven). This step only re-applies the
# M0 permission fixups and checks the weave landed intact.
set -u

fail() { echo "bayouos-bedrock-finalize: $*" >&2; exit 1; }

fix_setuid_root() {
  chown root:root "$1" || fail "chown $1"
  chmod 4755 "$1" || fail "chmod $1"
  [ "$(stat -Lc %a "$1")" = 4755 ] || fail "$1 must have mode 4755"
  [ "$(stat -Lc %u:%g "$1")" = 0:0 ] || fail "$1 must be owned by root:root"
  echo "Setuid permissions fixed: $1 (root:root 4755)"
}

# Chroot prep binds the installed Arch stratum over /usr.
for helper in /usr/bin/unix_chkpwd /bedrock/strata/arch/usr/bin/unix_chkpwd; do
  [ "$helper" = /usr/bin/unix_chkpwd ] || [ -e "$helper" ] || continue
  [ -f "$helper" ] || fail "missing PAM helper: $helper"
  fix_setuid_root "$helper"
done

for binary in su sudo passwd mount umount newgrp chsh chfn gpasswd; do
  path=/usr/bin/$binary
  if [ -f "$path" ] && [ ! -u "$path" ]; then
    fix_setuid_root "$path"
  fi
done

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

# Boot straight into the Arch stratum with no menu wait. The payload's
# bedrock.conf already defaults to arch:/sbin/init, but ships with
# timeout = 30, so Bedrock's init shows its stratum menu for 30 s at
# every boot (init script: timeout 0 + a valid default = immediate).
# Dylan's requirement 2026-11-27: no typing a number after install.
CONF=/bedrock/etc/bedrock.conf
[ -f "$CONF" ] || fail "bedrock.conf missing in target"
sed -i 's/^timeout = .*/timeout = 0/' "$CONF" || fail "bedrock.conf timeout edit failed"
grep -q '^timeout = 0' "$CONF" || fail "bedrock.conf timeout not 0 after edit"
grep -q '^default = arch:/sbin/init' "$CONF" || fail "bedrock.conf default init is not arch:/sbin/init"
echo "Bedrock init: default arch:/sbin/init, timeout 0 (boots straight in)"

# Spec section 8 requires the Grok Bot desktop app on both profiles.
# It was spec'd in 2026-11-26 but never packaged, so builds 13-19
# silently shipped without it (ouijabored66 noticed on the first
# bare-metal install, 2026-11-27). It is now a local package
# (distro/aur/grok-bot). Assert it landed so it cannot slip again.
[ -f /usr/share/applications/grok-bot.desktop ] \
  || fail "Grok Bot missing in target (spec section 8; distro/aur/grok-bot not in payload)"
[ -x "/opt/Grok Bot/grok-bot" ] \
  || [ -x "/bedrock/strata/arch/opt/Grok Bot/grok-bot" ] \
  || fail "Grok Bot binary missing in target"
echo "Grok Bot present: /opt/Grok Bot/grok-bot + desktop entry"
