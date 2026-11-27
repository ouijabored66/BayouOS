#!/bin/sh
# BayouOS install step: scope Snapper to /home (spec §7.1).
# Timeline snapshots, retention daily x7 / weekly x4, no hourly.
# Timers are enabled via services-systemd. Runs chrooted in target.
# --no-dbus is required: there is no D-Bus / snapperd inside the
# installer chroot, and plain snapper fails with a D-Bus error
# (M2 install test, 2026-11-27). The target /etc must also carry
# conf.d/snapper + snapper/configs (seeded in the payload), or
# snapper fails with "reading sysconfig-file failed".
set -eu

fail() { echo "bayouos-snapper: $*" >&2; exit 1; }

command -v snapper >/dev/null 2>&1 || fail "snapper not in target"

if ! snapper --no-dbus -c home list-configs 2>/dev/null | grep -q '^home '; then
  snapper --no-dbus -c home create-config /home || fail "create-config /home"
fi
snapper --no-dbus -c home set-config \
  TIMELINE_CREATE=yes \
  TIMELINE_CLEANUP=yes \
  TIMELINE_LIMIT_HOURLY=0 \
  TIMELINE_LIMIT_DAILY=7 \
  TIMELINE_LIMIT_WEEKLY=4 \
  TIMELINE_LIMIT_MONTHLY=0 \
  TIMELINE_LIMIT_YEARLY=0 \
  || fail "set-config home"

echo "snapper scoped to /home (daily7/weekly4, no hourly)"
