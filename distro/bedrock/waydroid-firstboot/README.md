# Waydroid first-boot finisher (payload files)

The woven payload's arch stratum gets these two files at weave
time (rig rebuild wires this in; the build-19.1 patched ISO placed
them by hand):

- `bayouos-waydroid-firstboot.sh` -> stratum `usr/local/bin/` (755)
- `bayouos-waydroid-firstboot.service` -> stratum
  `etc/systemd/system/`, plus a `multi-user.target.wants/` symlink

Why: builds 13-19 shipped the Waydroid package and its seeded
LineageOS images, but nothing ever ran `waydroid init` or enabled
the container service, so Waydroid looked installed and was not
(ouijabored66's first bare-metal install, 2026-11-27). The
finisher runs the init once on first boot, enables the container,
and disables itself.
