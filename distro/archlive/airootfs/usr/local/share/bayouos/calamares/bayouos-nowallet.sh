#!/bin/sh
# BayouOS install step: no KDE Wallet, no locking popups.
# Runs in the LIVE environment (dontChroot: true), after
# displaymanager, before etc-mirror and chroot-cleanup.
#
# ouijabored66 (2026-11-27): "remove kde wallet and any locking
# pop ups I hate those things". Two system-wide xdg configs, each
# written into BOTH etc layers (skeleton + arch stratum, the
# etc-mirror lesson):
#
#   kwalletrc [Wallet] Enabled=false
#     The KWallet subsystem is off for every user: no wallet is
#     created, kwalletd never starts, and no app can trigger the
#     unlock/create-wallet dialogs (Chromium etc. fall back to
#     their own plain storage). The kwallet package itself stays
#     installed — Plasma's kio links its library, so removing the
#     package would break file dialogs; disabling is the clean
#     removal from the user's point of view.
#
#   kscreenlockerrc [Daemon] Autolock=false, LockOnResume=false
#     The screen still blanks/sleeps per power settings, but it
#     never locks and never asks for a password on wake. (A user
#     can re-enable locking in System Settings if ever wanted;
#     SDDM's login password itself is untouched.)
set -u

ROOT=
if [ -n "${1:-}" ] && [ -d "$1/bedrock/strata/arch" ]; then
  ROOT=$1
else
  for d in /tmp/calamares-root-*; do
    [ -d "$d/bedrock/strata/arch" ] && ROOT=$d
  done
fi
[ -n "$ROOT" ] || { echo "nowallet: no Calamares target root found" >&2; exit 1; }
STRATUM=$ROOT/bedrock/strata/arch

for etc in "$ROOT/etc" "$STRATUM/etc"; do
  mkdir -p "$etc/xdg"
  printf '[Wallet]\nEnabled=false\n' > "$etc/xdg/kwalletrc"
  printf '[Daemon]\nAutolock=false\nLockOnResume=false\n' > "$etc/xdg/kscreenlockerrc"
done
echo "nowallet: KWallet disabled system-wide; screen autolock off"
