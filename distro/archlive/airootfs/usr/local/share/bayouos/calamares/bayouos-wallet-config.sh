#!/bin/sh
# BayouOS install step: KWallet + sign-in PAM wiring (replaces
# bayouos-nowallet.sh). Runs in the LIVE environment (dontChroot: true),
# after displaymanager and the bayousignin job, before etc-mirror and
# chroot-cleanup.
#
# Sign-in modes (bayousignin page; /etc/bayouos/signin-mode):
#   password  default KWallet behaviour: pam_kwallet5 keys the wallet
#             from the password, kwalletd creates it silently at first login.
#   pin|both  pam_bayouos_wallet.so feeds pam_kwallet5 a machine-derived
#             key, so the wallet opens silently after PIN or password.
# Either way there is no KWallet prompt. Written into BOTH etc layers
# (skeleton + arch stratum, the etc-mirror lesson):
#   xdg/kwalletrc, skel/.config/kwalletrc   wallet on, no first-use wizard,
#                                           Secret Service API on
#   xdg/kscreenlockerrc  [Daemon] Autolock=false, LockOnResume=false
#     (ouijabored66 2026-11-27: no locking pop-ups; Meta+L still locks,
#      and the lock screen takes the PIN in pin/both mode)
# Then bayouos-signin-apply edits pam.d (sddm, kde, sudo, polkit-1) in
# both layers. etc-mirror only copies systemd/system, sudoers.d,
# snapper, sddm.conf(.d), NetworkManager/conf.d and conf.d/snapper,
# and passwdmerge only touches passwd/group/shadow/gshadow, so neither
# overwrites what this step writes; this step covers both layers itself.
set -u

ROOT=
if [ -n "${1:-}" ] && [ -d "$1/bedrock/strata/arch" ]; then
  ROOT=$1
else
  for d in /tmp/calamares-root-*; do
    [ -d "$d/bedrock/strata/arch" ] && ROOT=$d
  done
fi
[ -n "$ROOT" ] || { echo "wallet-config: no Calamares target root found" >&2; exit 1; }
STRATUM=$ROOT/bedrock/strata/arch

for etc in "$ROOT/etc" "$STRATUM/etc"; do
  mkdir -p "$etc/xdg" "$etc/skel/.config"
  for f in "$etc/xdg/kwalletrc" "$etc/skel/.config/kwalletrc"; do
    printf '%s\n' '[Wallet]' 'Enabled=true' 'First Use=false' 'Default Wallet=kdewallet' \
      'Close When Idle=false' 'Leave Open=true' 'Prompt on Open=false' '' \
      '[org.freedesktop.secrets]' 'apiEnabled=true' > "$f"
  done
  printf '[Daemon]\nAutolock=false\nLockOnResume=false\n' > "$etc/xdg/kscreenlockerrc"
done

# The bayousignin job writes /etc/bayouos into both layers; make sure.
if [ -d "$ROOT/etc/bayouos" ]; then
  mkdir -p "$STRATUM/etc/bayouos"
  cp -a "$ROOT/etc/bayouos/." "$STRATUM/etc/bayouos/" || { echo "wallet-config: cannot mirror /etc/bayouos" >&2; exit 1; }
fi

mode=$(sed -n '1{s/[[:space:]]//g;p;}' "$STRATUM/etc/bayouos/signin-mode" 2>/dev/null || true)
HELPER=$STRATUM/usr/lib/bayouos/bayouos-pin-chkpwd
case $mode in
  pin|both)
    if [ ! -f "$HELPER" ] || [ ! -f "$STRATUM/usr/lib/security/pam_bayouos_wallet.so" ]; then
      echo "wallet-config: ERROR bayouos-signin is not in the target; falling back to password sign-in" >&2
      for etc in "$ROOT/etc" "$STRATUM/etc"; do
        [ -d "$etc/bayouos" ] && echo password > "$etc/bayouos/signin-mode"
      done
      mode=password
    fi ;;
esac
# Setuid can be lost in the payload (same M0 fixup as unix_chkpwd).
if [ -f "$HELPER" ]; then
  chown root:root "$HELPER" && chmod 4755 "$HELPER" || { echo "wallet-config: cannot fix $HELPER perms" >&2; exit 1; }
fi

APPLY=$STRATUM/usr/lib/bayouos/bayouos-signin-apply
[ -f "$APPLY" ] || APPLY=/usr/lib/bayouos/bayouos-signin-apply
[ -f "$APPLY" ] || { echo "wallet-config: bayouos-signin-apply not found" >&2; exit 1; }
for etc in "$ROOT/etc" "$STRATUM/etc"; do
  [ -d "$etc/pam.d" ] || { echo "wallet-config: no $etc/pam.d, skipped"; continue; }
  sh "$APPLY" "$etc" || { echo "wallet-config: PAM wiring failed in $etc" >&2; exit 1; }
done
echo "wallet-config: KWallet on (silent), screen autolock off, sign-in mode ${mode:-password}"
