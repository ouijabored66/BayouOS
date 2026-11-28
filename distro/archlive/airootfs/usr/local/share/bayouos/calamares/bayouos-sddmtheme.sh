#!/bin/sh
# BayouOS install step: point SDDM at the ChromeOS login theme.
# Runs in the LIVE environment (dontChroot: true), after
# displaymanager, before etc-mirror and chroot-cleanup.
#
# Why: the installed system's desktop uses the ChromeOS-dark theme,
# but SDDM kept its stock theme because nothing ever selected one
# (ouijabored66, 2026-11-27: the login screen should be ChromeOS,
# not default stock). The ChromeOS SDDM theme ships in the
# bayouos-theme-chromeos package (upstream ChromeOS-kde, sddm/6.0
# variant) at usr/share/sddm/themes/ChromeOS in the arch stratum.
# Write [Theme] Current=ChromeOS into sddm.conf.d in BOTH etc
# layers (skeleton + stratum, the etc-mirror lesson) — but only
# when the theme is actually present in the target: a Current
# pointing at a missing theme would drop SDDM to its fallback
# greeter, so until the theme package carries the SDDM theme the
# install keeps the stock greeter and this step just warns.
set -u

ROOT=
if [ -n "${1:-}" ] && [ -d "$1/bedrock/strata/arch" ]; then
  ROOT=$1
else
  for d in /tmp/calamares-root-*; do
    [ -d "$d/bedrock/strata/arch" ] && ROOT=$d
  done
fi
[ -n "$ROOT" ] || { echo "sddmtheme: no Calamares target root found" >&2; exit 1; }
STRATUM=$ROOT/bedrock/strata/arch
THEME=$STRATUM/usr/share/sddm/themes/ChromeOS

if [ ! -f "$THEME/Main.qml" ]; then
  echo "sddmtheme: WARNING ChromeOS SDDM theme not present in target ($THEME); leaving the stock login theme" >&2
  exit 0
fi

for etc in "$ROOT/etc" "$STRATUM/etc"; do
  mkdir -p "$etc/sddm.conf.d"
  printf '[Theme]\nCurrent=ChromeOS\n' > "$etc/sddm.conf.d/10-bayouos.conf"
done
echo "sddmtheme: SDDM login theme set to ChromeOS"
