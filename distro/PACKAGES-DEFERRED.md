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
- Grok Bot (official Linux installer)
- NoMachine (official package)
- yt-dlp from the pinned GitHub release, if it is not already pulled in as `yt-dlp` from extra
- ChromeOS-dark look-and-feel, Tela-dark icons, Vimix cursors (pinned theme build)
- btrfs-assistant, if it is still AUR-only
- Bitwarden, if the repo package name does not resolve
- abcde (not in core/extra/multilib on 2026-11-27; cdparanoia, flac, lame, vorbis-tools, and k3b are in the ISO)
- calamares (not in the official repos on 2026-11-27; M2 still owns the installer config)
- vkbasalt and lib32-vkbasalt (not in the official repos on 2026-11-27)

Discover is installed from the repo. Spec §8.3 says its PackageKit
backend should not ship; if `discover` hard-depends on PackageKit,
that dependency is recorded in the build log rather than hidden.
