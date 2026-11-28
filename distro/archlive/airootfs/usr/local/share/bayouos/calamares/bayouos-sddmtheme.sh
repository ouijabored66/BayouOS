#!/bin/sh
# BayouOS install step: SDDM login theme selection.
# Runs in the LIVE environment (dontChroot: true), after
# displaymanager, before etc-mirror and chroot-cleanup.
#
# HOTFIX 2026-11-27 (SPEC UPDATE 24): theme selection is DISABLED.
# The first bare-metal install of build 19.1 booted normally and
# SDDM ran, but the greeter drew a black screen on the desktop's
# RX 6700 XT — the same hardware where build 19's stock greeter
# worked. The only install-time delta touching the greeter was
# this step selecting the ChromeOS SDDM theme (c821ee9), so the
# theme is the prime suspect (greeter log not yet captured; treat
# as suspected, not proven). Until the theme's failure is
# diagnosed, installs keep the STOCK greeter: this step writes
# nothing and just logs. The theme files still ship in the
# bayouos-theme-chromeos package for later debugging.
# Re-enable only after a greeter log proves the theme loads.
set -u

echo "sddmtheme: HOTFIX — ChromeOS SDDM theme selection disabled (black greeter on first 19.1 install); keeping the stock login theme"
exit 0
