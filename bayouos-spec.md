# BayouOS — Build Spec (v1.0 Draft)

**Name: BayouOS** (os-release NAME/PRETTY_NAME = BayouOS; ID = bayouos)
**Drafted:** 2026-11-26, by Lumen for ouijabored66
**Status:** v1.0 draft — every design question is decided. Nothing built
yet. The working notes this draft was distilled from live in
`build-spec.md` (v0.1–v0.3 history, including how each choice was made).

> **DECISION — 2026-11-26 22:05 CST (ouijabored66): immutability is REMOVED
> from BayouOS.** The pre-decided fallback (§12) is adopted as the
> design: a conventional **mutable** Bedrock Linux — Arch stratum +
> native Debian (sid) stratum, normal pacman/apt updates. No ArkDep
> deployments, no read-only root, no deployment switching or boot
> counting. Everywhere this spec describes the immutable design
> (§1, §5, §7.1, §10 tests, M2/M3 milestones), this decision
> supersedes it. The /home Snapper setup and everything else in the
> spec carry over unchanged. Trigger: during the M0 spike, the
> Bedrock 0.7.31 hijack failed its sanity checks on the spike's 9p
> shared-folder root ("Unable to write to root filesystem") and
> ouijabored66 elected to drop the immutable variant rather than spend
> more time on it.

## 1. Vision

An Arch-based rolling distro, minimal and user-directed — with an
**immutable root**: the running system is never modified in place.
Updates build a whole new system deployment beside the old one and
switch on reboot; a bad update is undone by booting the previous
deployment. Debian rides natively as a second stratum (Bedrock) for
.deb-only software. Zen kernel for desktop responsiveness. One image
serves the AMD desktop and the MSI Claw handheld, with
hardware-detected profiles.

Precedents this design stands on: Garuda (Arch + Zen + Btrfs), Arkane
Linux (Arch + immutable Btrfs deployments via ArkDep), SteamOS
(immutable + Gamescope session), Bedrock Linux (native multi-distro
strata).

## 2. Design decisions (all settled)

| Area | Decision | Why |
|---|---|---|
| Base | **Arch Linux**, x86_64, rolling | ouijabored66's foundation choice |
| Immutability | **Read-only root; atomic deployments via ArkDep-style Btrfs deployments** (§5) | The running root is never written; updates are new deployments |
| Package manager | **pacman** for the system (at deployment-build time, §5); AUR helper **yay** for user-added packages, which are baked into the next deployment | Arch native; immutability moves installs from "live" to "deployment" |
| Debian layer | **Native, via Bedrock Linux** — Debian as a co-resident stratum beside Arch | No containers; apt runs natively in the same system (§4) |
| Kernel | **`linux-zen`** (official Arch repo) default; stock `linux` as fallback; **`linux-lts` as second fallback** | Zen is first-class on Arch — no third-party kernel repo; LTS is the different-generation safety net |
| Root filesystem | **Btrfs**, zstd compression | Deployments, subvolumes, compression |
| Rollback | **Deployment switching at boot** (previous deployments kept in the boot menu) + boot assessment | Replaces snap-pac/Snapper for the root (§5). **Snapper guards `/home` — scoped** (§7.1): documents/saves/configs only; games, caches, and Waydroid data live on their own unsnapshotted subvolumes |
| Installer | **Calamares** (graphical) | ouijabored66's pick: graphical installer |
| Desktop | **KDE Plasma, minimal profile — confirmed** | The only major desktop still shipping both X11 and Wayland sessions (this design needs both, §7.2); native home of the Plasma keyboard and Discover; ouijabored66's current desktop on PikaOS |
| Display sessions | **Plasma Wayland = default**; **Gamescope session = secondary** (gaming); Plasma X11 ships via AUR kwin-x11 but is not a working desktop on Plasma 6.8 (see §13 item 14) | ouijabored66's pick, revised 2026-11-27 |
| Hardware targets | Desktop (AMD RX 6700 XT) **and MSI Claw A1M** (handheld profile, §7) | ouijabored66's two machines; one image, DMI-detected profiles |
| Handheld support | **HHD (Handheld Daemon) preinstalled**, enabled on the handheld profile | Controller emulation, TDP control, overlay UI |
| Claw keyboard | **plasma-keyboard (KDE's Plasma virtual keyboard)** is the Claw's main on-screen keyboard | Native Plasma keyboard for Gamescope/desktop/login |
| Android apps | **Waydroid preinstalled** on both profiles (§8.1) | Android apps/games run in a LineageOS container |
| Gaming | **Gaming tools preinstalled** (§8.2) | Launchers, overlays, and compatibility layers ship in the image |
| Software stores | **Bazaar + KDE Discover preinstalled**, Flathub preconfigured (§8.3) | The immutable-friendly way to get apps |
| Init | systemd | Arch default |
| Boot | GRUB (needed for deployment boot entries), UEFI primary | ArkDep-style deployments integrate with GRUB |
| Build tool | **archiso** for the live/install image + **ArkDep** for the installed system's deployment machinery | §9 |

## 3. Repositories

- Arch official: `core`, `extra`, `multilib` (Steam/Wine 32-bit).
- Debian (native stratum, §4): `main contrib non-free non-free-firmware`,
  release = **sid** — Debian's rolling branch, chosen to match Arch's
  cadence — managed by apt in the stratum.
- AUR: helper only (yay), short list, PKGBUILDs read before building.
  AUR packages enter the system by being baked into a deployment (§5),
  never by mutating the running root.
- **No third-party binary repos.** Zen is official on Arch.

## 4. The Debian layer — native, via Bedrock ("Debian second")

Debian is **native** in the same running system — no Distrobox, no
container. The only technology that does this is **Bedrock Linux**:

- Arch installs first; **Bedrock hijacks it** into the `arch` stratum;
  `brl fetch debian` adds Debian as a second stratum. `pacman` and
  `apt` both work natively in one shell, one `/home`, one running
  system.
- **Division of labor:** Arch provides the kernel (linux-zen — one
  kernel total, Arch's), init (Arch systemd), desktop, and primary
  userland. Debian provides its userland + libraries for .deb
  software.
- **Delivery: pre-hijacked image.** The build VM performs the hijack +
  `brl fetch debian` (sid) once, and we ship the captured result —
  installs are fast and need no network for the Bedrock stage. The
  installer never hijacks anything; the complexity lives in the build
  pipeline (§9), where it belongs.
- **Immutability interplay — the design's biggest engineering risk
  (§12):** Bedrock expects a mutable root to weave strata; deployments
  freeze the root. The design answer: a deployment captures the *whole
  woven state* (both strata together), and a new deployment is built
  by updating both strata inside the build environment, never on the
  running system. Whether Bedrock survives deployment-switching
  cleanly is a **gating test** (§10.7), checked early by the M0 spike
  (§11) — v1 is not done until it passes.
- Debugging reality: first question for any problem is "which
  stratum?" (`brl which`, `brl list`). Accepted knowingly.
- Flatpak ships as a neutral extra source (and, on an immutable
  system, the natural home for most GUI apps — §5).

## 5. Immutability model

**What "immutable" means here** (the standard, sane scope): the system
root is read-only while running. `/home`, `/var`, and an `/etc`
overlay stay writable — user data and machine state are not frozen;
the *OS* is.

- **Deployments, ArkDep-style:** the root lives as Btrfs deployments
  under the deployment store. The running deployment is mounted
  read-only. An "update" = build a **new deployment** (pacman -Syu +
  ouijabored66's package list, applied inside the deployment, not the live
  root), register it in GRUB, reboot into it. The previous deployment
  stays bootable.
- **Retention: keep the last 3 deployments** (current + two back),
  pruned automatically when a new one lands. Btrfs block sharing keeps
  each deployment's real cost near the size of what changed, so 3 deep
  is cheap on both machines.
- **Boot counting (in v1):** a new deployment gets trial boots; if it
  never reaches a successful login, GRUB boot assessment falls back to
  the previous deployment automatically. This matters most on the
  Claw, where GRUB menus on handheld controls are miserable.
- **Why deployments, not root snapshots:** Snapper + snap-pac +
  grub-btrfs do not guard the root in this design — deployments do
  that job better (the whole root switches atomically instead of
  file-level snapshots of a live, mutating system). Snapper's one
  remaining job is `/home`, scoped (§7.1).
- **Installing software, the rules:**
  - System packages: added to ouijabored66's package list → included in the
    next deployment → available after reboot-into-new-deployment.
    (ArkDep supports exactly this list-driven image model.)
  - GUI apps day-to-day: **Flatpak**, through the preinstalled stores
    (§8.3) — system-level Flatpaks live in `/var/lib/flatpak`
    (writable @var), so they install, update, and persist without
    ever touching the immutable root or waiting on a deployment.
  - .deb software: apt inside the Debian stratum — stratum state is
    part of the deployment (§4), so stratum changes also land via a
    new deployment, or in the stratum's writable area if Bedrock's
    layout allows; **resolved by the §10.7 gating test**, not by hope.
  - Emergency escape hatch: a documented "mutable mode" (remount the
    deployment rw) exists for rescue only; changes made there are
    lost on the next deployment and the docs say so in bold.
- **/etc handling:** overlay — a writable upper layer persists local
  config changes across deployments; image defaults ship in the
  deployment. **/var:** its own writable subvolume (logs, databases,
  flatpak system installs, podman storage if ever used).
- **Updates UX:** one command (`sysupdate` wrapper script we ship):
  builds the new deployment, reports what changed (packages, kernel),
  offers reboot-now or later. Rollback = pick the previous deployment
  in GRUB; a failed boot auto-falls-back via boot counting.

## 6. Kernel plan

- Packages: `linux-zen` + headers (default); stock `linux` + headers
  as fallback; **`linux-lts` + headers as second fallback** — the
  older, different-generation kernel in case a whole upstream release
  is bad, accepting that the Claw's newest Intel bits prefer the newer
  kernels. All three kernels exist inside every deployment, all three
  are sbctl-signed at build time; GRUB offers deployment × kernel
  combinations, default = newest deployment + Zen.
- **Secure Boot: ON.** Arch kernels aren't distro-signed, so the
  design uses `sbctl`: the installer creates the machine's own keys,
  signs kernel + bootloader for every deployment, and enrolls the keys
  (with the standard warning to keep Microsoft's keys enrolled
  alongside for firmware/option-ROM compatibility). Signing hooks run
  at deployment-build time, so new deployments are signed before they
  ever boot.
- **Graphics, desktop:** AMD RX 6700 XT (Navi 22, verified by lspci
  2026-11-26). `amdgpu` is in-kernel; ship `mesa`, `vulkan-radeon`,
  `libva-mesa-driver`. No proprietary driver, no DKMS.
- **Graphics, Claw:** Intel Arc iGPU — `vulkan-intel`,
  `intel-media-driver`, `thermald`, `intel-ucode` (ships beside
  amd-ucode; each machine uses its own).
- **GPU scope (ouijabored66, 2026-11-27):** AMD + Intel only for now.
  NVIDIA support is deferred to a later phase — ship no NVIDIA
  drivers in the image (no `nvidia-utils`, no proprietary or DKMS
  NVIDIA stack). The stock `linux-firmware` set is unchanged;
  firmware blobs are not driver support.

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

Mount options: `compress=zstd:1,noatime,space_cache=v2` (writable
vols). ESP: FAT32, 2 GiB at `/boot` (bug #19: GRUB cannot read the kernels from the Btrfs root, so the ESP holds /boot itself and GRUB reads FAT natively). **Swap: swapfile on
@swap** (no zram), sized equal to RAM (32 GB desktop, 16 GB Claw) so
hibernation stays possible even though neither machine hibernates by
default today.

### 7.2 Handheld profile — MSI Claw A1M

At install/first boot a hook checks DMI (`product_name`); on the Claw:

- **HHD stack preinstalled:** `hhd`, `hhd-ui`, adjustor plugins.
  AUR-only on Arch → **built from AUR source at image-build time,
  version-pinned, baked in as prebuilt packages**; user machines never
  fetch them live. `hhd` service enabled on this profile only.
- HHD provides: controller emulation (gamepad Steam Input expects),
  TDP adjustment, fan/overlay controls via hhd-ui in Gamescope.
- **Gamescope session becomes the default** SDDM session on the Claw;
  Plasma X11 stays available for docked desktop use.
- **Main on-screen keyboard: plasma-keyboard (KDE's Plasma virtual keyboard)**,
  enabled by default (Plasma setting + SDDM greeter), covering
  Gamescope, desktop mode, and login.
- **Power:** s2idle suspend (Claw's native path); TDP defaults from
  HHD's Claw profile, not hand-rolled scripts.
- Dual-boot with the Claw's Windows install stays untouched.

### 7.3 Sign-in — password + PIN (both profiles; ouijabored66's addition 2026-11-26)

- The Calamares user step creates the account with a **full password**
  (the real credential — required for sudo/admin, as everywhere).
- The same GUI flow offers **PIN creation** alongside it: a 4–6 digit
  PIN the user sets during install for easy sign-in.
- The PIN unlocks the **graphical login (SDDM) and the lock screen**
  on both profiles — on the Claw it spares typing a full password on
  the on-screen keyboard; on the desktop it's a quick-unlock option.
- **The PIN is a master credential (ouijabored66's explicit decision
  2026-11-26):** it is also accepted for **sudo and admin
  authentication**, with the same standing as the password. The
  password remains as the second master credential.
- Implementation notes for the builder: PIN verified through PAM for
  the login, lock, and sudo/admin services, stored as a salted hash.
  Because a short numeric PIN is brute-forceable, attempt
  rate-limiting (backoff, then temporary PIN lockout requiring the
  password) is **mandatory** on every PIN path, sudo included. If the
  chosen PIN mechanism cannot be made sound, flag it back to ouijabored66
  rather than shipping a weak one.
- **DECISION 2026-11-27 (ouijabored66): password-only ships in M2.**
  The M2 builder flagged the PIN back per the note above (Calamares has
  no PIN field; sound PIN needs custom PAM work with mandatory lockout,
  untestable in the build sandbox). The sound design recorded in the
  project's PIN-DECISION.md (separate argon2id PIN hash in a root-only
  db, a dedicated PAM service with faillock wired into SDDM/login/sudo,
  brute-force probe as acceptance test) is approved for a later
  milestone (M5, paired with the Claw on-screen-keyboard work). This
  section remains the target design.

## 8. Package set (v1, deliberately small)

**Core:** base, base-devel, linux-zen + headers, linux + headers
(fallback), linux-lts + headers (second fallback), linux-firmware,
amd-ucode + intel-ucode, networkmanager, tailscale (installed by
default; ouijabored66 joins his tailnet after install — no credentials
baked into the image), sudo, btrfs-progs, firewalld (enabled by
default), ntfs-3g + exfatprogs (Windows/USB drive support),
noto-fonts + noto-fonts-emoji, arkdep
(deployment machinery — built/pinned at image time like HHD), grub,
efibootmgr, pipewire + wireplumber, bluez, power-profiles-daemon,
flatpak, sbctl (Secure Boot flow), snapper (for /home, §7.1).

**Desktop (minimal Plasma):** plasma-desktop, sddm, dolphin, konsole,
kate, ark, spectacle, plasma-nm, plasma-pa, kdeconnect, gwenview
(image viewer), okular (PDF/document viewer), bluedevil (Bluetooth
pairing GUI), cups + gutenprint (printing), btrfs-assistant (GUI for
the Snapper /home snapshots; pinned at image time if AUR-sourced),
gparted (disk/partition management — ouijabored66's pick over KDE Partition
Manager, 2026-11-26), isoimagewriter (KDE ISO Image Writer — writes
ISO files to USB sticks, 2026-11-26).
No office
suite — installable via Flatpak/list, not imposed. **Thunderbird is
the one mail/PIM exception: preinstalled and set as the default mail
client** (default mailto handler) on both profiles (ouijabored66,
2026-11-26). **No on-screen keyboard on the desktop profile** — no
panel keyboard button, nothing keyboard-related pinned or active
(ouijabored66's explicit note 2026-11-26). The on-screen keyboard is a
Claw-profile feature only (§7.2, plasma-keyboard).

**Media tools (ouijabored66, 2026-11-26):**
- **CD ripping, GUI and terminal:** K3b (GUI) and abcde (terminal),
  with cdparanoia, flac, lame, and vorbis-tools — for ripping discs
  ouijabored66 physically owns into his private library (his settled media
  rule, §13). **Build note (SPEC UPDATE 31):** abcde was missing from
  every 19.x build through 19.6 (it is AUR-only in Arch now); 19.7
  file-installs abcde 2.9.3 (the latest official tarball) with
  CDDBMETHOD=cddb via gnudb, because the image has no MusicBrainz Perl
  modules. The full rig rebuild should package abcde properly.
  **Build note (SPEC UPDATE 32):** cdrdao and dvd+rw-tools
  (growisofs) were likewise missing from both the desktop install
  and every ISO through 19.7; build 19.8 ships cdrdao 1.2.6-3 and
  dvd+rw-tools 7.1-13.
- **YouTube downloader (terminal):** `yt-dlp`, installed at image
  time from the official GitHub release binary (pinned version +
  checksum, self-updating), plus ffmpeg. For downloading ouijabored66's
  own videos. **Pinned in build 19.7 (SPEC UPDATE 31): yt-dlp
  2026.11.23, sha256
  e8665ed64d6b9172773e812f891fb707a0cb1ee8d9ef4fc1acb00cabee4c5256.
  It was missing from every 19.x build through 19.6 despite this
  section; the hand-place step now carries a shipped-file hash check.
- **iOS development (terminal; ouijabored66's addition 2026-11-27):**
  `xtool` — the cross-platform Xcode replacement he builds Lumen
  Voice with — installed at image time from the official GitHub
  release binary (pinned version + checksum; v1.24.0, sha256
  dbfd9d7216f077c84c171b688c4173c37c23ca76bf7fd185d1a9ae8a53dab59f
  at M2), as a single static binary in /usr/local/bin.
- **Music — Cider: REMOVED (ouijabored66, 2026-11-28, SPEC UPDATE 31):**
  Cider is **not in the image** from build 19.7 on. ouijabored66
  directed its removal after the 19.6 public release; the app, its
  library tree, and its icon/doc leftovers are all out (verified zero
  cider paths in the shipped 19.7 payload). Builds through 19.6
  shipped it as the default music app from his purchased copy. The
  Internet Radio Turner app below is the bundled radio app now.
- **Internet Radio Turner (ouijabored66's own; renamed 2026-11-28):**
  his standalone internet-radio app
  (github.com/ouijabored66/Cider-4-Radio-Plugin), shipped as its own
  app, from the project's official .deb (local package
  `distro/aur/free-radio`, pinned at image time) — **0.3.5 in build
  19.7**. It was "Free Radio" through build 19.6; the app was renamed
  for the App Store and everywhere else.
- **Office suite (ouijabored66, 2026-11-27):** **LibreOffice Still**
  (the stable branch, full suite — Writer, Calc, Impress, Draw,
  Base, Math), preinstalled on both profiles; official repo package
  `libreoffice-still` in `archlive/packages.x86_64`.
- **PokeMMO (ouijabored66, 2026-11-27):** the official portable
  PokeMMO client (pokemmo.com), placed at /opt/pokemmo at image
  time with a desktop entry; the directory ships user-writable
  because the client self-updates and writes its config there.
  ROMs are ouijabored66's own and are not part of the image.

**Grok Bot (ouijabored66, 2026-11-26):** the official Grok Bot desktop app,
installed at image time from the official Linux installer
(downloads.cursor.com stable channel, version pinned at build
time) — the same app ouijabored66 runs on his current desktop, which
Lumen Voice's cloud mode talks to. The installer itself is a free
download; using the app rides on ouijabored66's existing Grok plan.

**Terminal:** Konsole is the **only** terminal emulator in the
image and the default terminal on both profiles (ouijabored66,
2026-11-26) — no other terminal emulators ship.

**Browser:** Chromium, preinstalled and set as the **default
browser** (default handler for http/https and web MIME types) on
both profiles (ouijabored66, 2026-11-26).

**Password manager:** 1Password, preinstalled as the **default
password manager** on both profiles: the 1Password desktop app
(/usr/bin/1password) and the 1Password CLI `op` (/usr/bin/op), built
at image time from the official vendor downloads as the local
packages distro/aur/1password and distro/aur/1password-cli
(signatures verified against the 1Password code signing key).
**History:** the original spec (ouijabored66, 2026-11-26) named
Bitwarden, and build 19.8 shipped Bitwarden 2026.3.1-2 and Bitwarden
CLI 2026.2.0-1 (patched into the payload by hand). 1Password
replaces both; upgrading a 19.8 payload must remove them.

**Remote desktop:** NoMachine, preinstalled on both profiles
(ouijabored66, 2026-11-26) — the free edition, installed from NoMachine's
official Linux package at image time.

**Paint:** KolourPaint, preinstalled as the default paint app on
both profiles (ouijabored66, 2026-11-26).

**Default theme & wallpaper (ouijabored66, 2026-11-26):** the default
look-and-feel is **ChromeOS-dark** — the theme on ouijabored66's current
desktop: look-and-feel package `com.github.vinceliuice.ChromeOS-dark`,
Tela-dark icon theme, Vimix cursor theme, Aurorae window decoration.
Theme packages are fetched and pinned at image-build time like the
other pinned items (§8 preamble). The **default wallpaper is the
BayouOS swamp image** (branding asset, §13 / M6) on both profiles,
overriding the theme's own default wallpaper. The **SDDM login
screen was to use the matching ChromeOS SDDM theme** (upstream
ChromeOS-kde `sddm/6.0`, shipped by the theme package and selected
by the installer) — not the stock greeter (ouijabored66,
2026-11-27). The login theme itself is the stock Breeze theme
dressed as ChromeOS (ChromeOS background, accent color, logo and
name; theme package pkgrel 5, SPEC UPDATE 26): the upstream
ChromeOS SDDM theme failed at the greeter on two builds and is
not used.

**Sessions:** `gamescope` + a session script we ship in the overlay
(`/usr/share/wayland-sessions/gamescope-session.desktop`) — no AUR
dependency for the glue. SDDM default session = Plasma X11 on desktop
profile, Gamescope on handheld profile (§7.2).

**Handheld (baked in, Claw-activated):** hhd, hhd-ui, adjustor
plugins, vulkan-intel, intel-media-driver, thermald, mangohud.

### 8.1 Waydroid (both profiles)

- **Preinstalled:** the `waydroid` package (AUR → built and pinned at
  image time, same treatment as HHD/ArkDep) plus its container
  service; the Android (LineageOS **with Google apps — GAPPS
  flavor**) system image is **pre-seeded into the deployment** at
  build time, so first
  launch doesn't wait on a ~1.5 GB download. **Build note
  (SPEC UPDATE 32):** ouijabored66 directed GAPPS over vanilla on
  2026-11-28; build 19.8 seeds the official GAPPS system image
  (lineage-20.0-20260927-GAPPS-waydroid_x86_64, system.img
  2,582,528,000 bytes, zip sha256
  1d79df0b17ab8f79d66fd3b5f94500cc02f1abe149cf8caa391380092ede6e2a).
  In this image GMS lives in /system/product/priv-app (NOT
  /system/priv-app) — verification must look there, calling
  debugfs by its full path (/usr/sbin/debugfs; bare `debugfs` is
  not on the build host's PATH). The waydroid package must be
  pacman-registered in the image, not file-installed: earlier
  builds shipped waydroid, argon2, and chromaprint as bare files
  with no pacman DB entries (the "weave disease"); the build must
  register every package it places. Waydroid's mutable data
  lives in `/var/lib/waydroid` and `~/.local/share/waydroid` — both
  writable areas, so Android apps and their data survive deployment
  switches while the Waydroid binaries stay immutable with the OS.
- **Kernel:** needs the Android binder driver — `binder_linux` module
  shipped in the deployment's modules-load config (present in Arch's
  kernels and linux-zen; loaded at boot on both profiles).
- **The Wayland catch, handled:** Waydroid is a Wayland client. In the
  Plasma Wayland session and in Gamescope (the Claw's default) it runs
  natively. In the desktop's default **X11** session it launches
  through a nested Wayland compositor — the spec ships a
  `waydroid-launch` wrapper (cage) so double-clicking the Waydroid
  icon on X11 just works instead of erroring.
- GPU acceleration via the host's Mesa stack (AMD desktop, Intel
  Claw) — no separate driver work.

### 8.2 Gaming tools (preinstalled, both profiles)

Ships in the deployment; game libraries and prefixes live in `/home`
(writable user data, untouched by deployment switches):

**Standing rule (ouijabored66, 2026-11-26): free tools only — no
subscriptions.** Every preinstalled gaming tool is free (nearly all
open source); nothing in this set requires a paid tier or a
subscription to use. Steam's client is free; games are bought
individually as usual, and ouijabored66's existing library carries over.
Any future addition to this list must pass the same test.

- **Launchers:** Steam (multilib), Lutris, Heroic Games Launcher
  (AUR, pinned), Faugus Launcher (AUR, pinned — ouijabored66 already uses it
  on PikaOS), Bottles (Flatpak — upstream's recommended install, and
  the immutable-friendly one).
- **Cloud gaming (ouijabored66, 2026-11-26):** **Greenlight** (Flatpak —
  free, open-source client for Xbox cloud gaming and Xbox console
  home streaming) and **GeForce NOW** as a Chromium web-app launcher
  for play.geforcenow.com (no native Linux app exists; the browser
  is NVIDIA's official Linux route). GeForce NOW has a free tier;
  its paid tiers are a subscription — included at ouijabored66's explicit
  direction, same footing as Grok Bot (§8).
- **Battle.net (ouijabored66, 2026-11-26; method corrected
  2026-11-28, SPEC UPDATE 32):** no native Linux client exists.
  Battle.net ships **pre-installed through plain Wine only — never
  Lutris** (ouijabored66's standing rule; both build scripts
  hard-fail if a Lutris path is staged for it; Lutris the app still
  ships as a general gaming tool above). **Proven recipe
  (build 19.8):** create the prefix and run the official installer
  with the image's own Arch Wine 11.22, disabling the Wine crash
  dialog first (HKCU\Software\Wine\WineDbg ShowCrashDialog=0, set
  immediately after wineboot); the installer's two interactive
  screens (language, then install location — Continue buttons at
  (826,598) and (1167,541) on a 1920x1080 display) must be clicked
  through or pre-seeded, or the install stalls silently; the
  shipped launcher then runs the client under GE-Proton 9-27. GE
  builds cannot create the prefix (wine-ge 8-26 wineboot hangs;
  GE-Proton 9-27 wineboot fails, kernel32 c0000135), but GE-Proton
  9-27 runs the finished Arch-Wine-built prefix — verified in
  19.8 (LAUNCH-TEST-OK + GE-LAUNCH-OK). A launch test is required
  before the build may call Battle.net done. Free and consistent
  with the no-subscription rule above — a Battle.net account is
  free; games are bought individually.
- **Compatibility:** wine + winetricks, ProtonUp-Qt (AUR, pinned) and
  ProtonPlus (AUR, pinned — also already in ouijabored66's PikaOS stack) for
  fetching/managing Proton-GE and Wine builds, vkBasalt + lib32.
- **Performance & overlay:** MangoHud + lib32 (shared with the
  handheld set), GOverlay, GameMode + lib32, scx-scheds (sched-ext
  gaming schedulers, e.g. scx_lavd), CoreCtrl (AMD GPU
  profiles/fan control on the desktop).
- **Sessions:** the Gamescope session (§8) is the dedicated gaming
  session; on the desktop it sits beside the default X11 session, on
  the Claw it's the default (§7.2).

### 8.3 Software stores (preinstalled)

The app-store layer of the immutable design — stores install into the
writable Flatpak area, never the root:

- **Bazaar** — the curated Flatpak store (the one Bazzite ships),
  installed as a system Flatpak from the preinstalled set. **Flathub
  remote is preconfigured** out of the box.
- **KDE Discover** — Plasma's native store, shipped with the **Flatpak
  and fwupd backends only**: it browses/installs the same Flathub
  catalog, manages Plasma add-ons, and delivers **firmware updates**
  (LVFS) for both machines. Its PackageKit/pacman backend is *not*
  shipped — on an immutable root, system packages belong to
  deployments (§5), and the store shouldn't pretend otherwise.
- **Preinstall mechanism:** a flatpak preinstall list (Bazaar + the
  flatpak runtimes it needs) applied at install/first boot; system
  Flatpaks live in `/var/lib/flatpak` on @var, so the store set itself
  persists across deployment switches. **Build note
  (SPEC UPDATE 32):** no Flatpaks actually shipped in any 19.x
  build through 19.7 (the payload had no /var/lib/flatpak tree at
  all). Build 19.8 bakes the three Flatpaks into the image at
  build time — Bazaar (io.github.kolunmi.Bazaar), Bottles
  (com.usebottles.bottles), Greenlight
  (io.github.unknownskl.greenlight) — installed into the image's
  system Flatpak tree. The rig rebuild may move this to a
  first-boot preinstall list, but must verify the shipped tree.
- GNOME Software and Cosmic Store were considered and skipped: they
  duplicate Discover/Bazaar on a Plasma system. If a store can't work
  within the immutable model, it doesn't ship.

**Live/installer image adds:** calamares + our config,
arch-install-scripts, the Bedrock stage scripts (§9).

### 8.4 Desktop default: the DVD launcher (all builds, from 19.8)

Every install gets a **"DVD" launcher on the Desktop** (skeleton:
`etc/skel/Desktop/DVD.desktop` + `etc/skel/bin/bayouos-open-dvd`).
It is NOT a fixed link: at click time the script resolves whatever
disc is currently in the drive - the first mount under
`/bedrock/strata/debian/run/media/<user>/` that contains a
`VIDEO_TS` folder (fallback: the mount sourced from `/dev/sr0`,
then any first mount) - and opens that folder in Dolphin, ready
for the Dolphin "Rip DVD to library" service menu (HandBrake-based,
also a default from 19.8; full 19.8 notes in SPEC UPDATE 32). With
no disc inserted it posts a notification instead. Standing default
at ouijabored66's direction (2026-11-28).

### 8.5 Desktop icons (all builds, from 19.8)

Every install's Desktop (skeleton `etc/skel/Desktop/`) carries the
classic icon set, alongside the DVD launcher (8.4):

- **My Computer** - opens Dolphin at `/` (all drives via Places).
- **Networking** - link to `remote:/` (the KDE network location).
- **Internet** - the default browser (Chromium).
- **Trash Bin** - link to `trash:/`.

Standing defaults at ouijabored66's direction (2026-11-28).

### 8.6 Build 19.8 additions (SPEC UPDATE 32, 2026-11-29)

Build 19.8 closed the gap audit of 2026-11-28 (items the spec
listed that had never actually shipped). All of these are in the
shipped 19.8 payload, verified against the ISO itself:

- **Discord** 1:1.0.171-2 preinstalled (proprietary freeware; same
  exception class as Grok Bot and Battle.net).
- **Jellyfin** server + web 12.4-1 preinstalled, jellyfin.service
  enabled, and **the firewalld default zone opens 8096/tcp in the
  image** — standing rule: any shipped network service gets its
  port opened in the image, or it is unreachable on first boot
  (the desktop install proved this the hard way). A Dolphin
  service menu ("Add to Jellyfin library") ships too; it reads
  the user's own Jellyfin API key from
  ~/.config/bayouos/jellyfin-api.conf — no key is baked in.
- **KWallet is disabled system-wide in the image** (kwalletrc
  [Wallet] Enabled=false in every layer: skeleton /etc/xdg, the
  stratum /etc/xdg, and /etc/skel/.config) — ouijabored66's
  standing rule; the kwallet package itself is a hard Plasma
  dependency and stays, but its daemon can never start or prompt.
- **Muse as a Chromium web-app launcher**
  (/usr/share/applications/muse.desktop, Exec `chromium
  --app=https://muse.ai`, with the 512x512 Muse icon in
  hicolor) — mirrors the web app ouijabored66 uses on the desktop.
- **DVD rip service menu** (Dolphin, both profiles):
  HandBrakeCLI 1.11.2-1 + libdvdcss 1.6.0-1 ship, and the rip
  script scans the disc and encodes the **longest title** —
  HandBrakeCLI 1.11.2 dropped the --main-title flag, so no build
  may pass it. Pairs with the §8.4 DVD desktop launcher.
- **ai-desktop 0.5.0** ships in the skeleton
  (etc/skel/ai-desktop-venv, with the ~/bin/ai-desktop-gui
  launcher) so the desktop-control tooling ouijabored66 uses is
  present on a fresh install. Caveat: the baked venv's paths
  assume the installing username; the rig rebuild should create
  the venv at first boot instead.
- **Bluetooth:** bluetooth.service is enabled in the image and
  bluez-utils ships (bluetoothctl). On the desktop install the
  AX210 adapter was dead until the service was enabled — the
  enablement is part of the image now, not a post-install fix.
- **GeForce NOW launcher** (§8.2) ships as
  /usr/share/applications/geforce-now.desktop.

Build 19.8 record: ISO 15,604,318,208 bytes, sha256
3924420d7ff1ffae3e50f6b68f591bdd9e9d0b45bc13bd935d07140b0d2e07b4;
full contents, method, and lessons in BUILD-LOG.md (SPEC UPDATE
32 entry, 2026-11-29).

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

Stages: (1) `mkarchiso` → live/install ISO. (2) Installer lays down
the Btrfs layout (§7.1), creates deployment #1 from the image
definitions. (3) **Bedrock capture (build-side, §4):** a build VM
installs the Arch image, runs the Bedrock hijack + `brl fetch debian`
(sid), and the resulting woven system is captured as the deployment
source the installer actually lays down — so target machines receive
Arch + Debian already woven, no on-device hijack. Root steps are
ouijabored66's to approve/run. Every build tagged + checksummed; all
definitions in git before building, so any image reproduces.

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
   `-zen`); stock-kernel entry boots; LTS entry boots.
6. Flatpak app installs and runs (user-level, root untouched).
7. **Bedrock gating test:** `brl list` shows arch + debian; apt
   installs a .deb-only app natively and it runs; a deployment switch
   keeps both strata consistent and working on both sides of the
   switch.
8. Claw bare-metal (after 1–7): DMI profile fires; `hhd` running;
   Steam sees the emulated gamepad; TDP changes move real wattage;
   Gamescope is default session; plasma-keyboard appears in
   Gamescope, desktop, and SDDM; suspend/resume (s2idle) ×3 cycles.
9. Desktop hardware: amdgpu + Vulkan (`vulkaninfo --summary`) on Zen.
10. Waydroid: boots to the Android home screen on the desktop (X11 via
    the nested-compositor wrapper, and in a Plasma Wayland session)
    and on the Claw's Gamescope session; a test APK installs and runs;
    Android data persists across a deployment switch.
11. Stores: Bazaar and Discover both open on first boot with Flathub
    already configured; a test app installs from Bazaar; Discover
    shows firmware results (or a clean "no updates") and offers no
    pacman/PackageKit path.
12. Snapper: a file deleted from `/home` is restored from a timeline
    snapshot; a deleted game in `@games` does **not** stay pinned by
    any snapshot (space actually frees).

## 11. Milestones

- **M0 — Feasibility spike (throwaway):** in a VM on pikadesktop,
  prove the riskiest combination end-to-end — Arch hijacked by
  Bedrock with a Debian sid stratum, living under an ArkDep-style
  read-only deployment, then a second deployment built and switched
  to, with both strata still working (test §10.7 in miniature). If it
  fails, the design pivots (§12) before anything else is built.
- **M1** — Bootable live ISO (archiso profile).
- **M2** — Installer produces §7.1 layout + deployment #1; immutable
  boot proven (tests 2–3).
- **M3** — Update/rollback flow proven (test 4) — the immutability
  core.
- **M4** — Bedrock native Debian proven in the real image (test 7,
  gating).
- **M5** — Claw profile + HHD + plasma-keyboard proven (test 8).
- **M6** — Branding (BayouOS name, os-release, wallpaper), install
  guide.

## 12. Risks / honest caveats

- **Bedrock × immutable is unproven territory.** No mainstream distro
  ships that combination. The design contains it (deployments capture
  the whole woven state; M0 spike + gating test §10.7 check it
  early), but this is the feature most likely to force a redesign. If
  it fails its test, the fallback is **pre-decided by ouijabored66
  (2026-11-26): drop immutability, keep Bedrock Arch with the
  native Debian stratum.** **ADOPTED 2026-11-26 22:05 CST by
  ouijabored66's direct order** (see the decision banner at the top of
  this spec): the fallback IS the design now — conventional
  mutable root; the /home Snapper setup and the rest of the spec
  carry over unchanged.
- **Rolling + immutable changes the failure shape, for the better:**
  Arch updates occasionally break things; here a break costs one
  reboot into the previous deployment, never a rescue session.
- **AUR is unvetted.** Short list, read PKGBUILDs; arkdep, HHD,
  Waydroid, and the gaming launchers are the known exceptions, all
  pinned and built at image time.
- **Immutability friction is real:** no more "just pacman -S it" —
  installs wait for a deployment + reboot (Flatpak covers the
  impatient cases). That's the trade ouijabored66 is choosing.
- **Maintenance is forever.** Private images for ouijabored66's machines:
  fine. Public distribution would add security-response duties.

## 13. Decisions record (2026-11-26, all ouijabored66's picks)

1. Name: **BayouOS**.
2. Desktop: **KDE Plasma confirmed** (minimal profile).
3. Installer: **Calamares** (graphical).
4. AUR helper: **yay**.
5. Secure Boot: **stays ON**, sbctl own-keys flow.
6. Swap: **swapfile** on @swap, sized = RAM; no zram.
7. Fallback kernels: stock `linux` **and `linux-lts`** both ship.
8. Deployments: **keep last 3**; **boot counting in v1**.
9. Bedrock: **pre-hijacked image**; Debian stratum = **sid**.
10. Snapper: **kept, scoped to /home** (games/cache/Waydroid data on
    their own unsnapshotted subvolumes).
11. Waydroid: **preinstalled** on both profiles.
12. Gaming tools: **preinstalled** (§8.2).
13. Software stores: **Bazaar + KDE Discover** preinstalled, Flathub
    preconfigured.
14. Default session (2026-11-27, supersedes the 2026-11-26 X11 pick):
    **Plasma Wayland is the default session; Gamescope stays secondary.**
    Build 14 proved the X11 desktop cannot work on Plasma 6.8: upstream
    removed the XRandR backend from libkscreen (Wayland backend only), so
    plasmashell segfaults on X11 even with AUR kwin-x11 6.7.5 restored.
    The kwin-x11 + bayouos-plasma-x11-session packages still ship, but
    X11 is not the default and is not presented as a working session.
    Proven on build 15 (clean install, Wayland preselected by
    bayouos-profile-select, ChromeOS-dark + swamp wallpaper on first
    login).
