#!/bin/sh
# BayouOS: finish the Waydroid installation on first boot.
# The Android images are seeded in the image (/usr/share/waydroid-extra/images),
# but Waydroid still needs its one-time init — it registers the images and
# writes the container config under /var/lib/waydroid — and its container
# service enabled. Builds 13-19 shipped without this step, so Waydroid
# appeared installed but was never initialized. Runs once, then disables
# itself.
set -u
DONE=/var/lib/bayouos-waydroid-init.done
[ -e "$DONE" ] && exit 0
modprobe binder_linux devices=binder,hwbinder,vndbinder 2>/dev/null || true
waydroid init >/var/log/bayouos-waydroid-init.log 2>&1 || true
systemctl enable --now waydroid-container.service 2>/dev/null || true
touch "$DONE"
systemctl disable bayouos-waydroid-firstboot.service 2>/dev/null || true
exit 0
