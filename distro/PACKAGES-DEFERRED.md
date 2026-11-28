# Packages from spec §8 that are not in this live ISO's pacman list

The 2026-11-26 22:05 CST decision removed ArkDep and the read-only
root. `arkdep` is not a BayouOS package.

These spec items are not official Arch repo packages. They are
pinned at image time (AUR, Flatpak, or an upstream installer) and
are not in `archlive/packages.x86_64` because `mkarchiso` can only
install repo packages:

- Waydroid and its LineageOS image (AUR + seeded image)
- hhd, hhd-ui, adjustor (AUR, Claw profile)
- Heroic Games Launcher, Faugus Launcher, ProtonUp-Qt, ProtonPlus (AUR)
- Bottles and Greenlight (Flatpak)
- Bazaar (system Flatpak) and the Flathub remote
- Cider and the Free Radio plugin
- Grok Bot (official Linux .deb, repackaged as the local package `distro/aur/grok-bot` since 2026-11-27; the installer asserts its presence — it was missing from builds 13–19 because it had never been packaged)
- NoMachine (official package)
- yt-dlp from the pinned GitHub release, if it is not already pulled in as `yt-dlp` from extra
- ChromeOS-dark look-and-feel, Tela-dark icons, Vimix cursors (pinned theme build)
- btrfs-assistant, if it is still AUR-only
- Bitwarden, if the repo package name does not resolve
- abcde (not in core/extra/multilib on 2026-11-27; cdparanoia, flac, lame, vorbis-tools, and k3b are in the ISO)
- vkbasalt and lib32-vkbasalt (not in the official repos on 2026-11-27)

M2 update: `calamares` 3.4.2-2 is now AUR-pinned and built at image
time, the same pattern as the other AUR packages: snapshot vendored at
`distro/aur/calamares/`, pin manifest `distro/aur/PINNED`, builder
`distro/aur/build-aur.sh`, binary repo `bayouos-local` injected by
`distro/build-iso.sh`. All 11 depends/makedeps resolve in official
repos (verified 2026-11-27), so no third-party binary repo is used.
`calamares` + its official deps + `rsync` (unpackfs hard-requires it)
are in `archlive/packages.x86_64`. Installer config:
`archlive/airootfs/etc/calamares/` (spec §7 layout + §7.3 password
path); PIN path NOT shipped, see `distro/PIN-DECISION.md`.

Discover is installed from the repo. Spec §8.3 says its PackageKit
backend should not ship; if `discover` hard-depends on PackageKit,
that dependency is recorded in the build log rather than hidden.

Build 16 update (2026-11-27): the AUR set is now vendored, pinned, built,
and in the payload — hhd, hhd-ui, Heroic (heroic-games-launcher-bin),
Faugus, ProtonUp-Qt, ProtonPlus, plus python-inputs / python-steam /
python-gevent-eventemitter. adjustor is NOT shipped: hhd replaces it
upstream. Waydroid turned out to be an official extra package (not AUR);
its LineageOS images ship via the waydroid-image AUR package, seeded at
usr/share/waydroid-extra/images/. The build 16 confirmation install
passed with all of the above present. The other items on this list are
unchanged by build 16.
