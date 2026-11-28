# Custom Linux Distro — Build Spec (Draft v0.3)

**Name: BayouOS** (ouijabored66's pick 2026-11-26 — Lake Charles home turf.
os-release NAME/PRETTY_NAME = BayouOS; ID = bayouos.)
**Drafted:** 2026-11-26, by Lumen for ouijabored66
**Status:** Draft. Nothing built yet. Decisions marked **[OPEN]** need ouijabored66's pick before the first build.
**Change log:**
- v0.1: Debian base, Arch styling. Superseded by ouijabored66.
- v0.2: **Arch foundation, Debian second** (ouijabored66's correction); X11 default
  + Gamescope secondary; MSI Claw target with HHD preinstalled; Claw's main
  keyboard = plasma-keyboard (Plasma virtual keyboard); Debian **native via Bedrock**
  (no Distrobox — ouijabored66's explicit call).
- v0.3: **The system is immutable** (ouijabored66's call 2026-11-26) — read-only
  root, atomic deployments, §5. This replaces the Snapper/snap-pac rollback
  mechanism for the system root; see §5 for what changed and why.

## 1. Vision

An Arch-based rolling distro, minimal and user-directed — with an
**immutable root**: the running system is never modified in place. Updates
build a whole new system deployment beside the old one and switch on
reboot; a bad update is undone by booting the previous deployment.
Debian rides natively as a second stratum (Bedrock) for .deb-only
software. Zen kernel for desktop responsiveness. One image serves the
AMD desktop and the MSI Claw handheld, with hardware-detected profiles.

Precedents this design stands on: Garuda (Arch + Zen + Btrfs), Arkane
Linux (Arch + immutable Btrfs deployments via ArkDep), SteamOS (immutable
+ Gamescope session), Bedrock Linux (native multi-distro strata).

## 2. Design decisions (settled unless ouijabored66 overrides)

| Area | Decision | Why |
|---|---|---|
| Base | **Arch Linux**, x86_64, rolling | ouijabored66's foundation choice |
| Immutability | **Read-only root; atomic deployments via ArkDep-style Btrfs deployments** (§5) | ouijabored66's call. Running root is never written; updates are new deployments |
| Package manager | **pacman** for the system (at deployment-build time, §5); AUR helper **yay** (ouijabored66's pick 2026-11-26) for user-added packages, which are baked into the next deployment | Arch native; immutability moves installs from "live" to "deployment" |
| Debian layer | **Native, via Bedrock Linux** — Debian as a co-resident stratum beside Arch | ouijabored66's call: no containers; apt runs natively in the same system (§4) |
| Kernel | **`linux-zen`** (official Arch repo) default; stock `linux` as fallback; **`linux-lts` as second fallback** (ouijabored66's pick 2026-11-26) | Zen is first-class on Arch — no third-party kernel repo; LTS is the different-generation safety net |
| Root filesystem | **Btrfs**, zstd compression | Deployments, subvolumes, compression |
| Rollback | **Deployment switching at boot** (previous deployments kept in the boot menu) + boot assessment | Replaces snap-pac/Snapper for the root (§5). **Snapper guards `/home` — scoped** (ouijabored66's pick 2026-11-26, §7.1): documents/saves/configs only; games, caches, and Waydroid data live on their own unsnapshotted subvolumes |
| Installer | **Calamares** (graphical) | ouijabored66's pick 2026-11-26: graphical installer |
| Desktop | **KDE Plasma, minimal profile — confirmed** (ouijabored66, 2026-11-26) | The only major desktop still shipping both X11 and Wayland sessions (this design needs both, §7.2); native home of the Plasma keyboard and Discover, already in the design; ouijabored66's current desktop on PikaOS |
| Display sessions | **Plasma Wayland = default**; **Gamescope session = secondary** (gaming); Plasma X11 ships via AUR kwin-x11 but is not a working desktop on Plasma 6.8 (libkscreen 6.8 is Wayland-only; plasmashell segfaults on X11 — build 14 finding) | ouijabored66's pick 2026-11-26, revised by ouijabored66 2026-11-27 |
| Hardware targets | Desktop (AMD RX 6700 XT) **and MSI Claw A1M** (handheld profile, §7) | ouijabored66's two machines; one image, DMI-detected profiles |
| Handheld support | **HHD (Handheld Daemon) preinstalled**, enabled on the handheld profile | Controller emulation, TDP control, overlay UI (ouijabored66's pick) |
| Claw keyboard | **plasma-keyboard (KDE's Plasma virtual keyboard)** is the Claw's main on-screen keyboard | ouijabored66's pick; native Plasma keyboard for Gamescope/desktop/login |
| Android apps | **Waydroid preinstalled** on both profiles (§8.1) | ouijabored66's pick 2026-11-26; Android apps/games run in a LineageOS container |
| Gaming | **Gaming tools preinstalled** (§8.2) | ouijabored66's pick 2026-11-26; launchers, overlays, and compatibility layers ship in the image |
| Software stores | **Bazaar + KDE Discover preinstalled**, Flathub preconfigured (§8.3) | ouijabored66's pick 2026-11-26; the immutable-friendly way to get apps |
| Init | systemd | Arch default |
| Boot | GRUB (needed for deployment boot entries), UEFI primary | ArkDep-style deployments integrate with GRUB |
| Build tool | **archiso** for the live/install image + **ArkDep** for the installed system's deployment machinery | §8 |

## 3. Repositories

- Arch official: `core`, `extra`, `multilib` (Steam/Wine 32-bit).
- Debian (native stratum, §4): `main contrib non-free non-free-firmware`,
  release = **sid** — Debian's rolling branch, ouijabored66's pick "to match
  Arch" — managed by apt in the stratum.
- AUR: helper only, short list, PKGBUILDs read before building. AUR
  packages enter the system by being baked into a deployment (§5),
  never by mutating the running root.
- **No third-party binary repos.** Zen is official on Arch.

## 4. The Debian layer — native, via Bedrock ("Debian second")

ouijabored66's decision: Debian **native** in the same running system — no
Distrobox, no container. The only technology that does this is **Bedrock
Linux**:

- Arch installs first; **Bedrock hijacks it** into the `arch` stratum;
  `brl fetch debian` adds Debian as a second stratum. `pacman` and `apt`
  both work natively in one shell, one `/home`, one running system.
- **Division of labor:** Arch provides kernel (linux-zen — one kernel
  total, Arch's), init (Arch systemd), desktop, primary userland.
  Debian provides its userland + libraries for .deb software.
- **Delivery: pre-hijacked image** (ouijabored66's pick 2026-11-26). The build
  VM performs the hijack + `brl fetch debian` (sid) once, and we ship
  the captured result — installs are fast and need no network for the
  Bedrock stage. The installer never hijacks anything; the complexity
  lives in the build pipeline (§9), where it belongs.
- **Immutability interplay — the spec's biggest engineering risk (§5,
  §12):** Bedrock expects a mutable root to weave strata; deployments
  freeze the root. The design answer: a deployment captures the *whole
  woven state* (both strata together), and a new deployment is built by
  updating both strata inside the build environment, never on the
  running system. Whether Bedrock survives deployment-switching cleanly
  is a **gating test** (§10.7) — v1 is not done until it passes.
- Debugging reality: first question for any problem is "which stratum?"
  (`brl which`, `brl list`). Accepted knowingly.
- Flatpak ships as a neutral extra source (and, on an immutable system,
  the natural home for most GUI apps — §5).

## 5. Immutability model (v0.3 core change)

**What "immutable" means here** (the standard, sane scope): the system
root is read-only while running. `/home`, `/var`, and an `/etc` overlay
stay writable — user data and machine state are not frozen; the *OS* is.

- **Deployments, ArkDep-style:** the root lives as Btrfs deployments
  under the deployment store. The running deployment is mounted
  read-only. An "update" = build a **new deployment** (pacman -Syu +
  ouijabored66's package list, applied inside the deployment, not the live
  root), register it in GRUB, reboot into it. The previous deployment
  stays bootable. Garbage-collect all but the last 3 deployments
  **[OPEN: retention count]**.
- **What changed from v0.2, plainly:** Snapper + snap-pac + grub-btrfs
  no longer guard the root — deployments do that job better (the whole
  root switches atomically instead of file-level snapshots of a live,
  mutating system). Snapper may still guard `/home` **[OPEN]**.
- **Installing software, new rules:**
  - System packages: added to ouijabored66's package list → included in the
    next deployment → available after reboot-into-new-deployment.
    (ArkDep supports exactly this list-driven image model.)
  - GUI apps day-to-day: **Flatpak**, through the preinstalled stores
    (§8.3) — system-level Flatpaks live in `/var/lib/flatpak` (writable
    @var), so they install, update, and persist without ever touching
    the immutable root or waiting on a deployment.
  - .deb software: apt inside the Debian stratum — stratum state is
    part of the deployment (§4), so stratum changes also land via a
    new deployment, or in the stratum's writable area if Bedrock's
    layout allows; **resolved by the §10.7 gating test**, not by hope.
  - Emergency escape hatch: a documented "mutable mode" (remount the
    deployment rw) exists for rescue only; changes made there are lost
    on the next deployment and the docs say so in bold.
- **/etc handling:** overlay — a writable upper layer persists local
  config changes across deployments; image defaults ship in the
  deployment. **/var:** its own writable subvolume (logs, databases,
  flatpak system installs, podman storage if ever used).
- **Updates UX:** one command (`sysupdate` wrapper script we ship):
  builds the new deployment, reports what changed (packages, kernel),
  offers reboot-now or later. Rollback = pick the previous deployment
  in GRUB; a failed boot auto-falls-back via GRUB boot assessment
  (boot counting) — **in v1** (ouijabored66's pick 2026-11-26; matters most on
  the Claw, where GRUB menus on handheld controls are miserable).
- **Retention: keep the last 3 deployments** (current + two back),
  pruned automatically when a new one lands (ouijabored66's pick 2026-11-26).
  Btrfs block sharing keeps each deployment's real cost near the size
  of what changed, so 3 deep is cheap on both machines.

## 6. Kernel plan

- Packages: `linux-zen` + headers; stock `linux` + headers as fallback;
  **`linux-lts` + headers as second fallback** (ouijabored66's pick — the
  older, different-generation kernel in case a whole upstream release
  is bad, accepting that the Claw's newest Intel bits prefer the newer
  kernels). All three kernels exist inside every deployment, all three
  are sbctl-signed at build time (§6 Secure Boot); GRUB offers
  deployment × kernel combinations, default = newest deployment + Zen.
- **Secure Boot: ON** (ouijabored66's pick 2026-11-26). Arch kernels aren't
  distro-signed, so the design uses `sbctl`: the installer creates the
  machine's own keys, signs kernel + bootloader for every deployment,
  and enrolls the keys (with the standard warning to keep Microsoft's
  keys enrolled alongside for firmware/option-ROM compatibility).
  Signing hooks run at deployment-build time, so new deployments are
  signed before they ever boot.
- **Graphics, desktop:** AMD RX 6700 XT (Navi 22, verified by lspci
  2026-11-26). `amdgpu` is in-kernel; ship `mesa`, `vulkan-radeon`,
  `libva-mesa-driver`. No proprietary driver, no DKMS.
- **Graphics, Claw:** Intel Arc iGPU — `vulkan-intel`,
  `intel-media-driver`, `thermald`, `intel-ucode` (ships beside
  amd-ucode; each machine uses its own).

## 7. Btrfs layout + handheld profile

### 7.1 Subvolumes

| Subvolume | Mount | Notes |
|---|---|---|
| deployment store | `/arkdep` (tool-managed) | Holds the immutable deployments; running one mounts ro at `/` |
| `@home` | `/home` | Writable; **Snapper-guarded (scoped)** — timeline snapshots, retention daily ×7 / weekly ×4, no hourly. Protects documents, saves, dotfiles |
| `@games` | `/home/<user>/Games` (+ default Steam library) | Writable; **not** snapshotted — game installs are re-downloadable churn |
| `@home-cache` | `/home/<user>/.cache` | Writable; **not** snapshotted |
| `@waydroid-home` | `/home/<user>/.local/share/waydroid` | Writable; **not** snapshotted (system image data is on @var, §8.1) |
| `@var` | `/var` | Writable; logs, caches, machine state |
| `@etc-overlay` | (overlay upper for `/etc`) | Persists config changes across deployments |
| `@swap` | `/swap` | Swapfile only: no compression, no CoW |

Mount options: `compress=zstd:1,noatime,space_cache=v2` (writable vols).
ESP: FAT32, 2 GiB at `/boot` (bug #19: GRUB cannot read the kernels from the Btrfs root, so the ESP holds /boot itself and GRUB reads FAT natively). **Swap: swapfile on @swap**
(ouijabored66's pick 2026-11-26 — no zram), sized equal to RAM (32 GB desktop,
16 GB Claw) so hibernation stays possible even though neither machine
hibernates by default today.

### 7.2 Handheld profile — MSI Claw A1M

At install/first boot a hook checks DMI (`product_name`); on the Claw:

- **HHD stack preinstalled:** `hhd`, `hhd-ui`, adjustor plugins. AUR-only
  on Arch → **built from AUR source at image-build time, version-pinned,
  baked in as prebuilt packages**; user machines never fetch them live.
  `hhd` service enabled on this profile only.
- HHD provides: controller emulation (gamepad Steam Input expects),
  TDP adjustment, fan/overlay controls via hhd-ui in Gamescope.
- **Gamescope session becomes the default** SDDM session on the Claw;
  Plasma X11 stays available for docked desktop use.
- **Main on-screen keyboard: plasma-keyboard (KDE's Plasma virtual keyboard)**,
  enabled by default (Plasma setting + SDDM greeter), covering
  Gamescope, desktop mode, and login. (ouijabored66's pick 2026-11-26.)
- **Power:** s2idle suspend (Claw's native path); TDP defaults from
  HHD's Claw profile, not hand-rolled scripts.
- Dual-boot with the Claw's Windows install stays untouched.

## 8. Package set (v1, deliberately small)

**Core:** base, base-devel, linux-zen + headers, linux + headers
(fallback), linux-lts + headers (second fallback), linux-firmware,
amd-ucode + intel-ucode, networkmanager,
sudo, btrfs-progs, arkdep (deployment machinery — built/pinned at image
time like HHD), grub, efibootmgr, pipewire + wireplumber, bluez,
power-profiles-daemon, flatpak, sbctl (Secure Boot flow).

**Desktop (minimal Plasma):** plasma-desktop, sddm, dolphin, konsole,
kate, ark, spectacle, plasma-nm, plasma-pa, kdeconnect. No office suite,
no PIM — installable via Flatpak/list, not imposed.

**Sessions:** `gamescope` + a session script we ship in the overlay
(`/usr/share/wayland-sessions/gamescope-session.desktop`) — no AUR
dependency for the glue. SDDM default session = Plasma X11 on desktop
profile, Gamescope on handheld profile (§7.2).

**Handheld (baked in, Claw-activated):** hhd, hhd-ui, adjustor plugins,
vulkan-intel, intel-media-driver, thermald, mangohud.

### 8.1 Waydroid (both profiles)

- **Preinstalled:** the `waydroid` package (AUR → built and pinned at
  image time, same treatment as HHD/ArkDep) plus its container service;
  the Android (LineageOS, vanilla — no Google apps) system image is
  **pre-seeded into the deployment** at build time, so first launch
  doesn't wait on a ~1.5 GB download. Waydroid's mutable data lives in
  `/var/lib/waydroid` and `~/.local/share/waydroid` — both writable
  areas, so Android apps and their data survive deployment switches
  while the Waydroid binaries stay immutable with the OS.
- **Kernel:** needs the Android binder driver — `binder_linux` module
  shipped in the deployment's modules-load config (present in Arch's
  kernels and linux-zen; loaded at boot on both profiles).
- **The Wayland catch, handled:** Waydroid is a Wayland client. In the
  Plasma Wayland session and in Gamescope (the Claw's default) it runs
  natively. In the desktop's default **X11** session it launches
  through a nested Wayland compositor — the spec ships a
  `waydroid-launch` wrapper (cage) so double-clicking the Waydroid icon
  on X11 just works instead of erroring.
- GPU acceleration via the host's Mesa stack (AMD desktop, Intel Claw)
  — no separate driver work.

### 8.2 Gaming tools (preinstalled, both profiles)

Ships in the deployment; game libraries and prefixes live in `/home`
(writable user data, untouched by deployment switches):

- **Launchers:** Steam (multilib), Lutris, Heroic Games Launcher
  (AUR, pinned), Faugus Launcher (AUR, pinned — ouijabored66 already uses it
  on PikaOS), Bottles (Flatpak — upstream's recommended install, and
  the immutable-friendly one).
- **Compatibility:** wine + winetricks, ProtonUp-Qt (AUR, pinned) and
  ProtonPlus (AUR, pinned — also already in ouijabored66's PikaOS stack) for
  fetching/managing Proton-GE and Wine builds, vkBasalt + lib32.
- **Performance & overlay:** MangoHud + lib32 (already in the handheld
  set — one shared set now), GOverlay, GameMode + lib32, scx-scheds
  (sched-ext gaming schedulers, e.g. scx_lavd), CoreCtrl (AMD GPU
  profiles/fan control on the desktop).
- **Sessions:** the Gamescope session (§8) is the dedicated gaming
  session; on the desktop it sits beside the default X11 session, on
  the Claw it's the default (§7.2).

### 8.3 Software stores (preinstalled)

The app-store layer of the immutable design — stores install into the
writable Flatpak area, never the root:

- **Bazaar** (ouijabored66's named pick) — the curated Flatpak store (the one
  Bazzite ships), installed as a system Flatpak from the preinstalled
  set. **Flathub remote is preconfigured** out of the box.
- **KDE Discover** — Plasma's native store, shipped with the **Flatpak
  and fwupd backends only**: it browses/installs the same Flathub
  catalog, manages Plasma add-ons, and delivers **firmware updates**
  (LVFS) for both machines. Its PackageKit/pacman backend is *not*
  shipped — on an immutable root, system packages belong to
  deployments (§5), and the store shouldn't pretend otherwise.
- **Preinstall mechanism:** a flatpak preinstall list (Bazaar + the
  flatpak runtimes it needs) applied at install/first boot; system
  Flatpaks live in `/var/lib/flatpak` on @var, so the store set itself
  persists across deployment switches.
- GNOME Software and Cosmic Store were considered and skipped: they
  duplicate Discover/Bazaar on a Plasma system. If a store can't work
  within the immutable model, it doesn't ship.

**Live/installer image adds:** calamares + our config, arch-install-scripts,
the Bedrock stage scripts (§9).

## 9. Build pipeline

Build host: pikadesktop — verified 2026-11-26: 391 GB free, 16 cores,
31 GB RAM. First builds may run inside an Arch VM/container on it.

```
distro/                  (git repo)
  archlive/              archiso profile (releng-derived)
    packages.x86_64      §8 list
    airootfs/            overlay: deployment config, sddm defaults,
                         gamescope session, branding/os-release
  bedrock/               hijack + fetch scripts (§4 delivery)
  deployments/           arkdep image definitions + ouijabored66's package list
```

Stages: (1) `mkarchiso` → live/install ISO. (2) Installer lays down the
Btrfs layout (§7.1), creates deployment #1 from the image definitions.
(3) **Bedrock capture (build-side, §4):** a build VM installs the Arch
image, runs the Bedrock hijack + `brl fetch debian` (sid), and the
resulting woven system is captured as the deployment source the
installer actually lays down — so target machines receive Arch + Debian
already woven, no on-device hijack. Root steps are ouijabored66's to
approve/run. Every build tagged + checksummed; all definitions in git
before building, so any image reproduces.

## 10. Test matrix (v1 is "done" when all pass)

1. ISO boots live (UEFI) in QEMU/KVM on pikadesktop.
2. Install → Btrfs layout (§7.1) → boots into deployment #1.
3. **Immutability:** running root is read-only (a write attempt to
   `/usr` fails); `/etc` change persists across a deployment switch;
   `/home` and `/var` behave normally.
4. **Update flow:** `sysupdate` builds deployment #2 with a visible
   package change; reboot lands in #2; GRUB offers #1; booting #1
   fully restores the old system.
5. Default boot = newest deployment + Zen kernel (`uname -r` shows
   `-zen`); stock-kernel entry boots.
6. Flatpak app installs and runs (user-level, root untouched).
7. **Bedrock gating test:** `brl list` shows arch + debian; apt installs
   a .deb-only app natively and it runs; a deployment switch keeps both
   strata consistent and working on both sides of the switch.
8. Claw bare-metal (after 1–7): DMI profile fires; `hhd` running; Steam
   sees the emulated gamepad; TDP changes move real wattage; Gamescope
   is default session; plasma-keyboard appears in Gamescope, desktop,
   and SDDM; suspend/resume (s2idle) ×3 cycles.
9. Desktop hardware: amdgpu + Vulkan (`vulkaninfo --summary`) on Zen.
10. Waydroid: boots to the Android home screen on the desktop (X11 via
    the nested-compositor wrapper, and in a Plasma Wayland session)
    and on the Claw's Gamescope session; a test APK installs and runs;
    Android data persists across a deployment switch.
11. Stores: Bazaar and Discover both open on first boot with Flathub
    already configured; a test app installs from Bazaar; Discover
    shows firmware results (or a clean "no updates") and offers no
    pacman/PackageKit path.

## 11. Milestones

- **M1** — Bootable live ISO (archiso profile).
- **M2** — Installer produces §7.1 layout + deployment #1; immutable
  boot proven (tests 2–3).
- **M3** — Update/rollback flow proven (test 4) — the immutability core.
- **M4** — Bedrock native Debian proven (test 7, gating).
- **M5** — Claw profile + HHD + plasma-keyboard proven (test 8).
- **M6** — Branding (name, os-release, wallpaper), install guide.

## 12. Risks / honest caveats

- **Bedrock × immutable is unproven territory.** No mainstream distro
  ships that combination. The design contains it (deployments capture
  the whole woven state; gating test §10.7), but this is the feature
  most likely to force a redesign. If it fails its test, the fallback
  decision is ouijabored66's: drop immutability or drop native Debian —
  the spec does not silently choose.
- **Rolling + immutable changes the failure shape, for the better:**
  Arch updates occasionally break things; here a break costs one
  reboot into the previous deployment, never a rescue session.
- **AUR is unvetted.** Short list, read PKGBUILDs; arkdep + HHD are the
  known exceptions, both pinned and built at image time.
- **Immutability friction is real:** no more "just pacman -S it" —
  installs wait for a deployment + reboot (Flatpak covers the impatient
  cases). That's the trade ouijabored66 is choosing.
- **Maintenance is forever.** Private images for ouijabored66's machines:
  fine. Public distribution would add security-response duties.

## 13. Open questions for ouijabored66

1. ~~Name of the distro?~~ **Resolved 2026-11-26: BayouOS** (header).
2. ~~KDE Plasma confirmed, or a lighter desktop?~~ **Resolved
   2026-11-26: Plasma confirmed** (§2).
3. ~~Installer: Calamares or archinstall?~~ **Resolved 2026-11-26:
   Calamares (graphical)** (§2).
4. ~~AUR helper: paru or yay?~~ **Resolved 2026-11-26: yay** (§2).
5. ~~Secure Boot: sbctl or disable?~~ **Resolved 2026-11-26: Secure
   Boot stays ON, sbctl own-keys flow** (§6).
6. ~~Swap: swapfile or zram-only?~~ **Resolved 2026-11-26: swapfile
   on @swap, sized = RAM** (§7.1).
7. ~~`linux-lts` as second fallback, or stock is enough?~~ **Resolved
   2026-11-26: linux-lts included as second fallback** (§2, §6).
8. ~~Deployment retention + boot-counting timing?~~ **Resolved
   2026-11-26: keep last 3 deployments; boot counting in v1** (§5).
9. ~~Bedrock delivery + Debian release?~~ **Resolved 2026-11-26:**
   pre-hijacked image; Debian stratum = sid, to match Arch (§3, §4, §9).
10. ~~Snapper guarding `/home`: keep or drop?~~ **Resolved 2026-11-26:
    keep, scoped** — @home only, with games/cache/Waydroid data on
    their own unsnapshotted subvolumes (§7.1).
