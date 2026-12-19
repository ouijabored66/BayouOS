# BayouOS 19.8.3 ISO rebuild recipe

Target: BayouOS 19.8.3 (latest), XFCE on X11 desktop, LightDM GTK greeter, mutable Bedrock Linux (Arch stratum + native Debian sid stratum).

Owner rulings applied 2026-12-18 (Dylan Reed, supersede the shipped 19.8.3 patch where they disagree):
1. XFCE + LightDM are the desktop; Plasma and SDDM stay removed; the Gamescope session is kept.
2. **KWallet is DISABLED.** This supersedes the enabled-wallet text in section 5.3 and the shipped patch's `walletconfig` step: no wallet PAM, no wallet master key, installer step is `bayouos-nowallet`.
3. **Bitwarden is the password manager.** 1Password and `op` are NOT installed; the shipped patch's step 4c Bitwarden removal is reversed. This supersedes the 1Password rows in sections 4.4 and 4.7.
4. Cursor (desktop + CLI) stays in.
Where this recipe and the shipped `patch-iso.sh` disagree, this recipe states the intended build; the patch script must be brought in line before a rebuild.

Sources used for this recipe:
- GitHub `ouijabored66/BayouOS`, tag `v19.8.3` (commit `5efc4a2`, branch `feat/xfce-ai-desktop-19.8.2`), files `bayouos-spec.md`, `BUILD-LOG.md`, `distro/`.
- Local unpushed commits on top of `v19.8.3`: `c26d10a`, `f380612`, `d543df8`, `ad428ca`, `af24d8d`, `c974cf0`, `13eab83`, `0700fb9`, `542c3b0`, `bb0cce2`, `2460d8c` (HEAD `2460d8c`).
- GitHub release notes for `v19.8.3`.

Two paths produce 19.8.3:
- **Path A (verified method, used for the shipped 19.8.x builds):** start from the published `bayouos-19.8.iso` and run `distro/patch-19.8.3/patch-iso.sh`. This is the method the repo and build log document for 19.8.1 through 19.8.3.
- **Path B (from-scratch base):** rebuild the 19.8 base with the repo pipeline (`distro/aur/build-aur.sh`, `distro/bedrock/build-woven-root.sh`, `distro/build-iso.sh`), then run Path A. The 19.8 base was produced by patching earlier images in place on the Claw, so a from-scratch base must be checked against the 19.8 input hash and contents before patching.

Additions requested for this recipe: Print Screen (`xfce4-screenshooter` with XFCE shortcuts `Print`, `<Alt>Print`, `<Shift>Print`) and System Monitor (`xfce4-taskmanager`, shortcut `<Primary><Shift>Escape`). Both packages are already in the 19.8.3 `XFCE_PKGS` list and both shortcut sets are already in the shipped `xfce4-keyboard-shortcuts.xml`; this recipe keeps them and adds explicit verification.

---

## 1. Host prerequisites

### 1.1 Host
- x86_64 Debian or Arch Linux host, root access (`patch-iso.sh` requires root).
- Network access over HTTPS.
- Space: 90 GB free on the workdir filesystem, 40 GB free on the outdir filesystem (checked by the script; `SKIP_FREE_CHECK=1` bypasses). Allow extra for cached downloads. The workdir must allow execution (the patcher extracts an AppImage there).

### 1.2 Host packages
Debian/Ubuntu host:
```sh
sudo apt-get update
sudo apt-get install -y squashfs-tools xorriso libarchive-tools gzip zstd curl gpg git python3 util-linux coreutils
```
Arch host:
```sh
sudo pacman -S --needed squashfs-tools xorriso libarchive gzip zstd curl gnupg git python3 util-linux coreutils
```
Optional: `cosign` (adds a sigstore check of the Codex binary), `shellcheck`.

For Path B only: `archiso`, `qemu-system-x86`, OVMF (`/usr/share/OVMF/OVMF_CODE_4M.fd`), `qemu-img`, `nbd`/loop support, KVM (`/dev/kvm`), and a non-root build user with `base-devel` (makepkg refuses root).

### 1.3 Verify host
```sh
uname -m                                   # x86_64
for t in unsquashfs mksquashfs xorriso bsdtar gzip zstd curl gpg sha256sum sha512sum split mount mountpoint umount chroot timeout python3 unshare git; do command -v "$t" || echo "MISSING $t"; done
df -h .
```

---

## 2. Source tree

### 2.1 Get the repo at the latest 19.8.3 state
```sh
git clone https://github.com/ouijabored66/BayouOS.git BayouOS
cd BayouOS
git fetch --tags
git checkout feat/xfce-ai-desktop-19.8.2     # tip is tag v19.8.3 = 5efc4a2
git log -1 --format='%H %d'
```
The 11 later fix commits (`c26d10a` ... `2460d8c`) are not on GitHub. Apply them from the local checkout or a bundle before building; without them the build hits the failures listed in section 6.3.

### 2.2 Verify sources
```sh
git merge-base --is-ancestor 5efc4a2 HEAD && echo "contains v19.8.3"
git log --oneline 5efc4a2..HEAD              # expect the 11 fix commits when present
test -f distro/patch-19.8.3/patch-iso.sh && bash -n distro/patch-19.8.3/patch-iso.sh && echo SYNTAX-OK
grep -n 'iso-level 3' distro/patch-19.8.3/patch-iso.sh
grep -n 'APT_LISTBUGS_FRONTEND=none' distro/patch-19.8.3/patch-iso.sh
grep -n -- '--no-sandbox' distro/patch-19.8.3/patch-iso.sh
```

---

## 3. Base system and Bedrock strata

### 3.1 Design
- Base: Arch Linux x86_64, rolling, mutable root (immutability removed by decision 2026-11-26 22:05 CST).
- Bedrock Linux 0.7.31 hijacks Arch into stratum `arch`; `brl fetch` adds Debian sid as stratum `debian`.
- Kernels: `linux-zen` (default), `linux` (fallback), `linux-lts` (second fallback), plus headers.
- Installed layout: Btrfs `compress=zstd:1,noatime,space_cache=v2`; subvolumes `@` (/), `@home` (/home), `@var` (/var), `@games`, `@home-cache`, `@waydroid-home`, `@swap` (swapfile = RAM); ESP FAT32 2 GiB mounted at `/boot` (bug #19 fix); GRUB UEFI.
- The installer never hijacks; it unpacks the pre-woven payload `bayouos-root.sfs`.

### 3.2 Bedrock installer pin
| item | value |
|---|---|
| version | 0.7.31 |
| file | `bedrock-linux-0.7.31-x86_64.sh` |
| url | https://github.com/bedrocklinux/bedrocklinux-userland/releases/download/0.7.31/bedrock-linux-0.7.31-x86_64.sh |
| sha256 | `bc8191eae73507bb6c510805eabe9bab22e0df8a6b455466b141802fffd4d5c5` |

### 3.3 Path B: build the woven payload (`distro/bedrock/build-woven-root.sh`)
Needs a live ISO in `distro/out/` first (M1 archiso build of `distro/archlive`).
1. Stage 1: live ISO + blank 80G qcow2 target disk. `weave-guest-stage1.sh` makes GPT + one btrfs partition, `pacstrap -c` the profile package list (`/run/archiso/bootmnt/bayouos/x86_64/pkglist.x86_64.txt`), runs `genfstab -U`, enables NetworkManager, and stages `hijack-and-fetch.sh` and the Bedrock installer in target `/root`. Marker: `WEAVE-STAGE1-DONE`.
2. Stage 2: direct-kernel boot of the target disk. `weave-guest-stage2.sh` runs `hijack-and-fetch.sh`: CA bundle set root:root 644; `printf 'Not reversible!\n' | sh bedrock-linux-0.7.31-x86_64.sh --hijack arch`; patches `/bedrock/share/brl-fetch/distros/debian` (link `/bin/sh` to dash, call `/usr/sbin/debootstrap`); runs `/bedrock/bin/brl fetch -r sid -m http://deb.debian.org/debian -n debian -s -e debian` (absolute path; bare `brl` exits 127 before the first Bedrock boot). Marker: `WEAVE-STAGE2-DONE`.
3. Stage 3: live ISO + woven disk. `weave-guest-stage3.sh` sets `timeout = 0` in `/bedrock/etc/bedrock.conf`, masks `systemd-firstboot.service` in the Arch stratum, sets `unix_chkpwd` to 4755, and runs `mksquashfs ... -comp zstd -Xcompression-level 3 -noappend -e proc sys dev run tmp mnt`. Host picks up `bayouos-root.sfs` into `distro/archlive/airootfs/usr/local/share/bayouos/`.

Verify payload:
```sh
unsquashfs -s distro/archlive/airootfs/usr/local/share/bayouos/bayouos-root.sfs
unsquashfs -l distro/archlive/airootfs/usr/local/share/bayouos/bayouos-root.sfs | grep -E 'bedrock/strata/(arch|debian)$|bedrock/etc/bedrock.conf'
```

### 3.4 Path B: build the base ISO (`distro/build-iso.sh`)
1. `distro/aur/build-aur.sh` as a non-root build user: verifies each `distro/aur/PINNED` snapshot and upstream hash, builds with makepkg, fills `distro/archlive/custompkgs/`, `repo-add bayouos-local.db.tar.gz`.
2. Stage a copy of `distro/archlive`, append `[bayouos-local]` repo stanza.
3. `sudo rm -rf` the mkarchiso work dir first (a stale work dir makes mkarchiso exit 0 without rebuilding), then `mkarchiso -v -w <work> -o distro/out <staged profile>`.

Archiso profile facts (`distro/archlive/profiledef.sh`): `iso_name=bayouos`, `iso_label=BAYOUOS`, `install_dir=bayouos`, `bootmodes=('uefi.systemd-boot')`, kernel params `console=ttyS0,115200 console=tty0`, squashfs `-comp zstd -Xcompression-level 3`; `unix_chkpwd` 4755 in `file_permissions`. `pacman.conf`: core, extra, multilib; `DisableDownloadTimeout`; curl resume `XferCommand` with 10 retries.

### 3.5 Path A input: published 19.8 ISO
| item | value |
|---|---|
| file | `bayouos-19.8.iso` |
| size | 15,604,318,208 bytes |
| sha256 | `3924420d7ff1ffae3e50f6b68f591bdd9e9d0b45bc13bd935d07140b0d2e07b4` |
| source | v19.8 GitHub release, split parts: `cat bayouos-19.8.iso.part-* > bayouos-19.8.iso` |

Verify:
```sh
stat -c %s bayouos-19.8.iso        # 15604318208
sha256sum bayouos-19.8.iso         # 3924420d7ff1ffae3e50f6b68f591bdd9e9d0b45bc13bd935d07140b0d2e07b4
```

---

## 4. Packages and third-party artifacts

### 4.1 Base live/profile package list (`distro/archlive/packages.x86_64`, 19.8 base)
```
amd-ucode arch-install-scripts ark base base-devel bluedevil bluez btrfs-progs
cdparanoia chromium corectrl cups discover dolphin dosfstools e2fsprogs edk2-shell
efibootmgr exfatprogs ffmpeg firewalld flac iptables flatpak fwupd gamemode gamescope
goverlay gparted grub gst-plugins-bad gst-plugins-base gst-plugins-good gst-plugins-ugly
gst-python gtk4 gutenprint gwenview intel-media-driver intel-ucode isoimagewriter k3b
kate kdeconnect kolourpaint konsole lame libadwaita lib32-gamemode lib32-mangohud
lib32-vulkan-intel lib32-vulkan-radeon libreoffice-still linux linux-firmware
linux-headers linux-lts linux-lts-headers linux-zen linux-zen-headers lutris mangohud
memtest86+ memtest86+-efi mkinitcpio mkinitcpio-archiso networkmanager noto-fonts
noto-fonts-emoji ntfs-3g okular pipewire pipewire-jack plasma-desktop plasma-nm
plasma-pa power-profiles-daemon python-gobject qt6-multimedia-ffmpeg sbctl scx-scheds
sddm snapper spectacle squashfs-tools steam sudo syslinux tailscale tesseract-data-eng
thermald ttf-nerd-fonts-symbols thunderbird vorbis-tools vulkan-intel vulkan-radeon
winetricks wireplumber wine xdg-desktop-portal-kde xdg-utils calamares kcoreaddons
kpmcore libpwquality qt6-declarative qt6-svg rsync yaml-cpp
```
Arch repo package versions are rolling and not pinned in the spec (unpinned / no sha256 in spec). The 19.8.3 patch removes the Plasma/KDE packages from this set (section 6.9) and adds the XFCE set (section 4.3). Vulkan provider pins (`vulkan-radeon`, `lib32-vulkan-radeon`, `vulkan-intel`, `lib32-vulkan-intel`) prevent pacman from choosing `nvidia-utils`; no NVIDIA drivers ship.

### 4.2 Pinned AUR packages (`distro/aur/PINNED`)
| package | version | snapshot sha256 | upstream sha256 |
|---|---|---|---|
| calamares | 3.4.2-2 | `a6e6abef13c10bd3055dd23877ee973e627eba5576281cd5abd6cbe9b6d0f8f4` | `733bbbb00dc9f84874bd5c22960952f317ea2537565431179fa2152b2fbfdccc` |
| kwin-x11 | 6.7.5-5 | `dc6ea154407deed8a0da237a8c508c3f1c99f827bb75d4bfc2485ad4250ffc20` | `995236b90e3e92626a4991dcea47c9fcfa9bf163fdf01f2abe00e467fc9f2291` |
| python-inputs | 0.5-4 | `740f5c0ae844e7bdb07457b2b56334ac350bee6c1e84cc42185b849558072399` | `d8e8a4b54747e102c4ab27f9eff0e6d64207690d7dbc75d2f6c6364881066fee` |
| python-gevent-eventemitter | 2.1-6 | `2ffea027cc74a99d376468e89f256d116ccda0da1498338b6820c5aec4e79fd4` | `ec44e3a69c3eab31462babc089d6d650be49e5186258f6284e43b9c7398926b1` |
| python-steam | 2.0.0.alpha1-3 | `5bea467db7e013994080bbfc6f95ebab2c86a1d5e184b273602122cdb8ca5d6d` | `6447a3c97248885b44b73fec3bdcaee0421fe3e6e062d1bb195b9de3acc7eb0a` |
| hhd | 4.1.12-1 | `dde69a6790a74090411574fbe4db703e42cb2dd1ddf0d1050efced9baef90f16` | `643ae94174a2b4901692beb885ad8a1dcbcaa4a42fb320c01d1b6624e345fa00e635a137934eb70ac68ea90e864ffed267ccf54ab6b681efbf6acf211362900e` (sha512) |
| protonplus | 0.6.9-1 | `86b21034e1399123f69aab8bf99aa2eb3c5373f686309162c7d0435cde4cea43` | `d259e6f5ee04d20bf2adb80a0d1207a9b5dd9b77a1f7bbf8c0042535942f6583` |
| faugus-launcher | 2.5.9-1 | `a54e9975b19f8e6f80e38e81148c740e737754ea3adbaec64cd8298ba99c075c` | SKIP |
| heroic-games-launcher-bin | 2.22.4-1 | `cdeeb7b7507776204d83c57f2716219eb7c834f136f2cbcd83f7334552e6277e` | `a5a798ee49bb4a20d3d163f46f39382389974cf4f818b49aa715e1b74d2a0eb0` |
| protonup-qt | 2.16.0-1 | `8af6203c7ccc7245ca6e4978651ff9d852d1a94b87fbb3bf2d661c4fc689d89c` | `e09435bdec57818af41fedbe17eac4a838bb33915eeff95c13302de37df5ab89` |
| hhd-ui | 3.4.2-1 | `ee66fcea09a9c975eacaf54dcba3a39cf0c818e76a9354c09e232cd36af09fd6` | `6301a12e4a992993a887dafcbb9e864616a8b440050bc6f871670ac9a422716a0d5b6edf95ac4ea5b6c2b858db3dd8325332c6dffd1f3ac2c404d3994f87e444` (sha512) |
| waydroid-image | 20.0.20261022-1 | `5b54fb6163862006c061460e0d8db68bda4a56c1a04e081fdc1b538d10f1e456` | `053552725bf4ae25e2d3f7e6f1947203294aa9d73dc17fe1f3abe646e5d3bd8a` |

`kwin-x11` and `bayouos-plasma-x11-session` (Plasma X11) are removed by 19.8.3. `adjustor` is not built separately (merged into hhd).

### 4.3 XFCE desktop package set installed by 19.8.3 (`XFCE_PKGS`, Arch stratum)
```
exo garcon thunar thunar-volman tumbler xfce4-appfinder xfce4-panel
xfce4-power-manager xfce4-session xfce4-settings xfce4-terminal xfconf xfdesktop
xfwm4 xfce4-whiskermenu-plugin xfce4-screensaver xfce4-notifyd xfce4-clipman-plugin
xfce4-pulseaudio-plugin xorg-xinit xorg-server webp-pixbuf-loader fuse2
network-manager-applet blueman pavucontrol mousepad ristretto xfce4-screenshooter
thunar-archive-plugin file-roller atril xfce4-taskmanager mugshot polkit-gnome
lightdm lightdm-gtk-greeter xdg-desktop-portal-gtk
```
- **Print Screen:** `xfce4-screenshooter`.
- **System Monitor:** `xfce4-taskmanager`.
- Kept KDE packages: `kdeconnect`. KWallet is not kept: `kwallet`/`kwallet-pam` come out with the KDE set, and any residual kwallet is disabled (section 5.3). GNOME Keyring is not used.

### 4.4 Local 19.8.3 packages (built by `patch-iso.sh` step 4d/4n)
| package | version | source URL | sha256 | signature |
|---|---|---|---|---|
| bitwarden | 2026.3.1-2 (19.8 base) | Arch repo package, carried in the payload | n/a | Password manager (owner ruling 2026-12-18). NOT a local package and NOT removed; the shipped 19.8.3 step 4c removal is reversed. 1Password and `op` are not installed. |
| bitwarden-cli (`bw`) | 2026.2.0-1 (19.8 base) | Arch repo package, carried in the payload | n/a | Companion CLI for Bitwarden. |
| grok-bot | 1.11.3-1 | https://downloads.cursor.com/grokbot/stable/54b433c79d03a12404eb11ca3cb74992591d2e8a/linux/x64/grok-bot_1.11.3_amd64.deb | `3273d8139d69ec5c19155323a4e46f214cd34dfa1f6a1ac1f0428b29752aefda` | cross-checked against Cursor's signed apt index (key `380FF4BCDC34A4BD92A3565342A1772E62E492D6`) while listed; pinned PKGBUILD sha256 used when the index no longer lists 1.11.3 |
| cursor | 3.33.38-1 | https://downloads.cursor.com/production/a8bfc87b85413db79ee7568771c0de26b85f5150/linux/x64/deb/amd64/deb/cursor_3.33.38_amd64.deb | `e033b435e9b7e89fb72bada31112166d2c7236bab5ff000c42ff006b7b828b23` | sha256 pin only |
| antigravity | 2.39.0-1 | https://storage.googleapis.com/antigravity-public/antigravity-hub/2.39.0-6460267027103744/linux-x64/Antigravity.tar.gz | `0f32b62a9fc6a72f65b33f0796e0c4aa1ae199f7a69c0581dec36c5ef92986a0` | sha256 pin only |
| antigravity-ide | 2.10.0-1 | https://edgedl.me.gvt1.com/edgedl/release2/j0qc3/antigravity/stable/2.10.0-5643617398816768/linux-x64/Antigravity%20IDE.tar.gz | `f95d60362a342e7a19186825b4dde57d5031eb9d1c820519a967ed2fc824d09d` | sha256 pin only |
| bayouos-signin | 1.0-3 | repo sources (`distro/aur/bayouos-signin`) | see PKGBUILD `sha256sums` | n/a |
| muse-for-linux | 0.1.0.r1.g55e6d58-1 | https://github.com/itonia149/muse-for-linux/archive/55e6d5842cf82b6e5af47f8f549412d91fd10f59.tar.gz | `0874813d9244da674d3f6013fadbc729e974092b1ccc6aed57686c5b7ae96000` | sha256 pin only |
| calamares (temporary, only if the payload lacks it) | 3.4.2-2 | vendored `distro/aur/calamares` | see 4.2 | n/a |

Local PKGBUILDs depend on `mesa` instead of `libgbm` (fix `f380612`).

### 4.5 Repository and vendor artifacts installed by 19.8.3
| artifact | version | URL | hash | verification |
|---|---|---|---|---|
| ChatGPT for Linux (`chatgpt-bin`, bundles ChatGPT + Codex) | 26.1212.42035-1 | https://persistent.oaistatic.com/codex-app-prod/linux/arch/26.1212.42035/x86_64/chatgpt-bin-26.1212.42035-1-x86_64.pkg.tar.zst (+ `.sig`); key https://persistent.oaistatic.com/codex-app-prod/linux/arch/26.1212.42035/repository-signing-key.gpg | `8a8961e64d9c40a33852b007b9b3cb032a553af9368c3385dd93e4468549f672` | detached signature, key `3BFA0E4AE8B8CC16A2D9BA684A3B4A566C4660E4` |
| Claude Desktop (`claude-desktop`, Debian stratum) | 19.28495.1 | apt: `deb [arch=amd64,arm64 signed-by=/usr/share/keyrings/claude-desktop-archive-keyring.asc] https://downloads.claude.ai/claude-desktop/apt/stable stable main`; key https://downloads.claude.ai/claude-desktop/key.asc | `ee0369ee509df6869a6181ea3cf25d0815a8fb802899ab5951b262e468f5b011` | apt chain + sha256 pin, key `31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE` |
| Codex CLI | 0.175.0 | https://github.com/openai/codex/releases/download/rust-v0.175.0/codex-x86_64-unknown-linux-musl.tar.gz (sigstore: same path `.sigstore`) | `9ed2110b4f0a2792faa7ee5a6bec2c56c14204470affbdef0f03c4c184299c42` | sigstore via cosign when available |
| Claude Code | 2.1.332 | https://downloads.claude.ai/claude-code-releases/2.1.332/linux-x64/claude; manifest `.../2.1.332/manifest.json` + `.sig`; key https://downloads.claude.ai/keys/claude-code.asc | `a2df1f41bb00250992926420d0063f89b127cb81abdd284dbefb80c50ff1d026` | signed manifest, key `31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE` |
| Antigravity CLI (`agy`) | 1.5.27 | https://storage.googleapis.com/antigravity-public/antigravity-cli/1.5.27-6126849739325440/linux-x64/cli_linux_x64.tar.gz | sha512 `10e4b681c388e020d56f25e07c1838d5dee2a23a57b2cd36bc354c02a58d212b6cbc3b0b7e713c8acd697ac1e74317abbd60aeebb6351ae21c3a158c7ecef8be` | unsigned upstream |
| Cursor CLI (`cursor-agent`, `agent`) | 2026.12.04-3564be9 | https://downloads.cursor.com/lab/2026.12.04-3564be9/linux/x64/agent-cli-package.tar.gz | `49a6a2d2c1aa87ad1156d1e639bdefc679c698e90191f7ef591803824063bc68` | unsigned upstream |
| Grok Build TUI | 2.0.21 | https://storage.googleapis.com/grok-build-public-artifacts/cli/unified/agent-host-2.0.21-linux-x86_64 (try `.zst`, else `.gz`); digest reference https://x.ai/cli/unified/agent-host-2.0.21-linux-x86_64.sha256 | `c2e1e0e9b2fdc73e22ca750b739661e937f235ae5813dd2c4549c350f55bc08a` (uncompressed binary) | sha256 pin |
| Grok Build Agents Window | 3.34.23 | https://downloads.cursor.com/production/33714e40ca193af7d35bce37ea8f21bc8f26ec32/linux/x64/Cursor-3.34.23-x86_64.AppImage | `c8dfdc4907853182ad437cd9e4c0b1a4702e1e291005aefdf70fab76d1c894c5` | sha256 pin |

### 4.6 Desktop assets (`distro/patch-19.8.3/assets`)
| file | sha256 |
|---|---|
| `ChromeOS-Dark.tar.gz` | `e26bfff7438195a68f7315b16889aa5600d9863d8d5f1a43a2861bf799a8818f` |
| `Tela-icons-usr-share.tar.gz` | `0daa100ef9ff7ac4a0b50a042c6e38978b7bab63068641d2f9ab9277931220d9` |

### 4.7 19.8 base contents carried forward (from spec and BUILD-LOG)
- yt-dlp 2026.11.23, sha256 `e8665ed64d6b9172773e812f891fb707a0cb1ee8d9ef4fc1acb00cabee4c5256` (official GitHub release binary).
- xtool v1.24.0, sha256 `dbfd9d7216f077c84c171b688c4173c37c23ca76bf7fd185d1a9ae8a53dab59f`, `/usr/local/bin/xtool`.
- abcde 2.9.3 (file-installed, CDDBMETHOD=cddb via gnudb), cdrdao 1.2.6-3, dvd+rw-tools 7.1-13.
- Internet Radio Turner 0.3.5 (local package `distro/aur/free-radio`; PKGBUILD in repo is 0.3.3 from release v0.3.4).
- Waydroid GAPPS seed `lineage-20.0-20260927-GAPPS-waydroid_x86_64`, system.img 2,582,528,000 bytes, zip sha256 `1d79df0b17ab8f79d66fd3b5f94500cc02f1abe149cf8caa391380092ede6e2a`; first-boot finisher `bayouos-waydroid-firstboot`.
- Discord 1:1.0.171-2; Jellyfin server + web 12.4-1 (service enabled, firewalld opens 8096/tcp); HandBrakeCLI 1.11.2-1 + libdvdcss 1.6.0-1; bluez-utils, bluetooth.service enabled.
- Flatpaks baked: `io.github.kolunmi.Bazaar`, `com.usebottles.bottles`, `io.github.unknownskl.greenlight`.
- Battle.net preinstalled through plain Wine only (never Lutris), prefix built with Arch Wine 11.22, runtime GE-Proton 9-27.
- PokeMMO client at `/opt/pokemmo`; NoMachine; GeForce NOW launcher.
- Skeleton desktop: DVD launcher, My Computer, Networking, Internet, Trash Bin.
- Bitwarden + Bitwarden CLI (19.8) stay as the password manager (owner ruling 2026-12-18); 1Password is not installed. The 19.8 Muse Chromium web app is removed and replaced by `muse-for-linux`.

---

## 5. System, desktop, user and skeleton configuration (19.8.3)

### 5.1 Desktop and login
- XFCE on X11 is the only desktop on the live USB and new installs. Plasma/KDE and SDDM are removed; Plasma session entries (`wayland-sessions/plasma.desktop`, `plasmawayland.desktop`, `xsessions/plasma.desktop`, `plasmax11.desktop`) and unowned `kwin_x11`/`startplasma-x11` are removed from payload Arch stratum and live rootfs. Gamescope session kept for the Claw.
- LightDM + GTK greeter. `/etc/lightdm/lightdm.conf.d/50-bayouos.conf`:
```
[Seat:*]
greeter-session=lightdm-gtk-greeter
user-session=xfce
```
  No installed-system autologin (`users.conf`: `displayAutologin: false`, `doAutologin: false`).
- `/etc/lightdm/lightdm-gtk-greeter.conf`:
```
[greeter]
theme-name=ChromeOS-Dark
icon-theme-name=Tela-dark
background=/usr/share/wallpapers/BayouOS/contents/images/bayouos-wallpaper.webp
user-background=false
```
- `display-manager.service` -> `/usr/lib/systemd/system/lightdm.service`.
- First boot `bayouos-profile-select`: DMI product name matching `*Claw*`/`*A1M*` -> `user-session=gamescope-session` and enables hhd, thermald, bayouos-claw-first-login; otherwise `user-session=xfce`. Writes `/etc/lightdm/lightdm.conf.d/60-bayouos-profile.conf`.
- Theme: ChromeOS-Dark GTK theme, Tela / Tela-dark / Tela-light icons, BayouOS alligator wallpaper at `/usr/share/wallpapers/BayouOS/contents/images/bayouos-wallpaper.webp`; `/usr/share/backgrounds/xfce/xfce-x.svg` symlinked to it; `webp-pixbuf-loader` installed.
- Whisker Menu profile button: `command-profile` = `mugshot` in `xfce4-panel.xml`.
- Panel launchers 13–16: Terminal Emulator, File Manager, Web Browser, Application Finder.
- MIME defaults (`/etc/skel/.config/mimeapps.list`): directories -> Thunar; text -> Mousepad; images -> Ristretto; PDF -> Atril; archives -> File Roller; terminal -> `xfce4-terminal.desktop`. `helpers.rc`: `TerminalEmulator=xfce4-terminal`, `FileManager=thunar`.
- KDE Connect: `/etc/xdg/autostart/kdeconnect-indicator-xfce.desktop`; hidden daemon autostart in skeleton suppresses duplicates.
- Grok Bot: `/usr/local/bin/grok-bot-keepalive` started by `/etc/xdg/autostart/grok-bot-xfce.desktop` (`OnlyShowIn=XFCE`); launches `grok-bot` with no wallet flag (KWallet is disabled, section 5.3).
- Old KDE autostart entries removed: baloo_file, gmenudbusmenuproxy, kaccess, org.kde.discover.notifier, org.kde.plasma-fallback-session-restore, org.kde.plasmashell, polkit-kde-authentication-agent-1, powerdevil, xembedsniproxy. `kdeglobals` removed from skel.
- 13 xfconf channels copied into `/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/`; `xfce4-desktop.xml` also into `/etc/xdg/...`.

### 5.2 Print Screen and System Monitor
Packages: `xfce4-screenshooter`, `xfce4-taskmanager` (in `XFCE_PKGS`, section 4.3).

Shortcuts shipped in `assets/xfconf/xfce4-keyboard-shortcuts.xml` (custom commands):
| key | command |
|---|---|
| `Print` | `xfce4-screenshooter` |
| `<Alt>Print` | `xfce4-screenshooter -w` |
| `<Shift>Print` | `xfce4-screenshooter -r` |
| `<Primary><Shift>Escape` | `xfce4-taskmanager` |

The `default` section of the same channel sets `Print`, `<Alt>Print`, `<Shift>Print` to empty so the custom bindings apply. The file is installed into every skeleton by `desktop_defaults`. If a rebuilt image lacks these bindings, add the four `custom` properties above to `assets/xfconf/xfce4-keyboard-shortcuts.xml` and the two packages to `XFCE_PKGS`.

### 5.3 Lock, power, sign-in, wallet
- Lock: `xfce4-screensaver.xml` enables the saver and lock; idle activation delay 30 (minutes); lock enabled. `<Primary><Alt>l` = `xflock4`.
- Lock-screen fix: `unix_chkpwd` root:root 4755 in the Arch stratum (and payload `/usr` if separate) and live rootfs; installer `bayouos-bedrock-finalize.sh` enforces it and repairs `su sudo passwd mount umount newgrp chsh chfn gpasswd` if setuid is missing.
- Setuid/setgid repair in step 4a: `unix_chkpwd` 4755; `su sudo passwd mount umount newgrp chsh chfn gpasswd pkexec fusermount3 newuidmap newgidmap` 4755 if missing; `/usr/lib/polkit-1/polkit-agent-helper-1` 4755; `/usr/lib/dbus-daemon-launch-helper` 4750 root:dbus. `pacman -Qkk` mode/owner report saved to `pacman-Qkk-report.txt`.
- Sign-in choice (Calamares `bayousignin` page after `users`): Password, PIN, or Both. PIN checked by setuid `/usr/lib/bayouos/bayouos-pin-chkpwd` against a yescrypt hash in `/etc/bayouos/pin/<user>` (0600); 5 failures lock PIN for 300 s; password always works. Default `/etc/bayouos/signin-mode` = `password`.
- **KWallet DISABLED everywhere (owner ruling 2026-12-18, supersedes the shipped 19.8.3 wallet enablement).** `[Wallet] Enabled=false` in both etc layers (`etc/xdg/kwalletrc`, `etc/skel/.config/kwalletrc`) and in the live session. No `pam_kwallet` in LightDM PAM, no wallet master key, no `org.freedesktop.secrets` wallet service. The PIN helper (above) never touches KWallet. Installer step is `bayouos-nowallet` (section 7); the shipped patch's `walletconfig` module/step is removed.
- No-sleep / lingering: the repo and release notes record no ISO-level change for auto-suspend, screen blanking, or user lingering; those were applied on the installed desktop (auto-suspend off, screen stays on, lingering on for the user). Not baked by `patch-iso.sh`.

### 5.4 AI tools
- Codex CLI 0.175.0, Claude Code 2.1.332, Antigravity CLI 1.5.27 in `/opt/ai-cli/`, linked from `/usr/local/bin` (`codex`, `claude`, `agy` + `antigravity`).
- Grok Build TUI 2.0.21 at `/opt/grok-build/agent-host-2.0.21`, linked as `/usr/local/bin/grok` (and `agent`/`gork` only if free). Agents Window 3.34.23 at `/opt/grok-build-desktop/` with launcher `grok-build.desktop`.
- `/etc/profile.d/bayouos-ai-cli.sh` adds `/usr/local/bin` to PATH and sets `DISABLE_AUTOUPDATER=1`.
- All four AI coding agents are present as CLIs **and** as desktop apps: Grok (Grok Build TUI + Grok Bot 1.11.3 + Agents Window), Claude (Claude Code + Claude Desktop, Debian stratum), Antigravity (`agy` + Antigravity + Antigravity IDE), Codex (Codex CLI + ChatGPT for Linux).
- Desktop apps: ChatGPT for Linux, Claude Desktop (Debian stratum), Antigravity, Antigravity IDE, Muse for Linux, Grok Bot 1.11.3. (No 1Password — Bitwarden is the password manager, section 4.4.)
- **Muse browser app pinned to the Desktop folder (owner ruling 2026-12-18):** a Chromium web-app launcher for `https://muse.ai` (the 19.8 form: `chromium --app=https://muse.ai`, icon `muse.png` 512x512) placed in the skeleton Desktop folder (`/etc/skel/Desktop`) alongside the classic icon set, in addition to `muse-for-linux`. This reverses the shipped 19.8.3 step 4m removal for the Desktop pin.
- Cursor: the 19.8.3 patch and release notes include Cursor desktop 3.33.38 and Cursor CLI 2026.12.04-3564be9 (`cursor-agent`, `agent`). Cursor is installed by `patch-iso.sh` as committed.
- No logins, tokens or app state: fail if `.cursor`, `.config/Cursor`, `.antigravity`, `.config/Antigravity*`, `.config/ChatGPT`, `.config/Claude`, `.grok`, `.grok-build`, `.config/Grok*`, `.config/grok*` exist under `/root` or `/etc/skel`.

---

## 6. Build 19.8.3 (Path A): `distro/patch-19.8.3/patch-iso.sh`

### 6.1 Run
```sh
sudo distro/patch-19.8.3/patch-iso.sh bayouos-19.8.iso /big/work /big/out
```
Optional env: `FILES="rel/path ..."` (live-rootfs files to copy), `GPG_KEY=<keyid>` (re-sign `airootfs.sfs`), `SKIP_FREE_CHECK=1`, `BAYOU_RESUME_STEP7=1`, `BAYOU_RESUME_STEP8=1`.
The script re-execs itself under `unshare --mount --propagation slave`. Any error stops it; the EXIT trap unmounts everything. Discard a failed workdir with `sudo distro/patch-19.8.3/clean-workdir.sh /path/to/old-work`.

### 6.2 Steps in order
1. **Step 1** verify input size 15604318208 and sha256; check free space.
2. **Step 2** `xorriso -indev ... -report_el_torito as_mkisofs` saves boot options; record volume id; `xorriso -osirrox on -indev ... -extract / `.
3. **Step 3** unpack `airootfs.sfs` and payload `/usr/local/share/bayouos/bayouos-root.sfs` with `-xattrs`; record compressor, block size, zstd level of both.
4. **Step 4c** move stray `waydroid-1.6.3` pacman db entry aside. **Owner ruling 2026-12-18 reverses the rest of this step as shipped: Bitwarden is KEPT — do not remove `bitwarden`, `bitwarden-cli`, or their launchers; verify both are installed.**
5. **Step 4x** `pacman -Sy` once, then full upgrade with XFCE set: `pac_install -Su <XFCE_PKGS>`; check `/usr/share/xsessions/xfce.desktop`; copy `pam.d/xfce4-screensaver` to payload etc if separate. `pac_install` retries mirror downloads 4 times (5 s apart), then fetches missing files and signatures from `https://archive.archlinux.org/packages/<first letter>/<name>/<file>`.
6. **Step 4d** install `base-devel sudo`; create system build user `bayoubuild`; copy PKGBUILDs (the 1Password packages are NOT built or installed — owner ruling 2026-12-18); preflight local build dependencies through providers (fail fast); resolve the Grok Bot digest (`signed-sha256.sh`; exit 3 = verified index lacks the version, fall back to pinned PKGBUILD sha256; digest must equal the PKGBUILD pin); build each local package as `bayoubuild` with `makepkg --noconfirm --cleanbuild` (no `-s`; dependencies installed beforehand as root via `makepkg --printsrcinfo` + `pacman -T` + `pac_install --asdeps`); move pre-existing unowned conflicting files (old `/opt/Grok Bot`) to `$WORK/preexisting-unowned/` and prune empty unowned `/opt` dirs; `pacman -U`; check versions; rewrite polkit owners to `unix-group:wheel` where a local package requires it.
7. **Step 4a** `pacman -Qkk` report and setuid repair (5.3).
8. **Step 4e** AI CLIs: fetch and verify Codex, Claude Code (signed manifest), agy (sha512), Cursor CLI; install into `/opt/ai-cli`; link; write profile.d; check each `--version` in chroot with a throwaway HOME; confirm no state under `/root`.
9. **Step 4j** Grok Build TUI (verify sha256) and Agents Window AppImage (verify sha256, extract, root-owned, launcher and icon).
10. **Step 4f** sign-in (no wallet): install `bayouos-signin`; extract sign-in files into live rootfs (and payload `/usr`); PIN helper 4755; verify live Calamares 3.4.x, Qt6, `ldd -r` of helper, PAM module, plugin; patch live `settings.conf` (add `bayousignin` after `users` in show and exec, keep `bayouos-nowallet`, drop `sddmtheme`); **KWallet disabled in live and payload layers (`Enabled=false`, owner ruling 2026-12-18 — no walletconfig module, no kwallet-pam, no wallet PAM)**; write `signin-mode=password` in payload layers; apply password-mode PAM.
11. **Step 4h** ChatGPT: verify sha256, key fingerprint, detached signature; `pacman-key --add/--lsign-key`; `pacman -U`; check version; register `[openai-chatgpt]` repo; fetch `openai-chatgpt.db` (+ optional `.sig`).
12. **Step 4m** remove the 19.8 Muse Chromium web app (names `muse` or `muse[-_.]...`, never `muse-for-linux`); record removed paths; confirm none remain.
13. **Step 4n** build and install `muse-for-linux`; check version.
14. **Step 4p** mark kept packages explicit; record `pacman -Dk` baseline; compute removal cascade `pacman -Rcp --print` of installed `REMOVE_PKGS`; abort if a protected package is in the cascade; save wallpaper; `pacman -Rns`; restore wallpaper; fail on new missing dependencies; remove old KDE autostart entries.
15. **Step 4g** remove `bayoubuild`, build dir, pacman cache (keep tailscale/jellyfin files); unmount chroot.
16. **Step 4i** Debian stratum: install Claude Desktop key and apt source; `apt-get update`; download-only install, check .deb sha256; install `claude-desktop=19.28495.1` with `--no-install-recommends`; check version; `apt-get clean`. All apt calls run with `DEBIAN_FRONTEND=noninteractive APT_LISTBUGS_FRONTEND=none`.
17. Login/state scan (`nologin_scan`).
18. **Step 5** live `unix_chkpwd` 4755; copy changed `distro/archlive/airootfs` files (always finalize script and login/profile files; never tailscale/jellyfin paths; skip `settings.conf`, patched in place); remove obsolete sddmtheme files. **Step 5a** desktop files and defaults in Arch stratum and payload; remove Plasma sessions from live rootfs; mask live `systemd-firstboot.service`; write `/etc/bayouos-release-patch` (19.8.3 + date) in live and payload.
19. **Step 6** `mksquashfs` payload then live with original options plus `-noappend -xattrs -no-progress` (as root); regenerate `airootfs.sha512`; drop or re-sign `airootfs.sfs.sig`.
20. **Step 7** rebuild ISO replaying original boot options with the original volume id:
```sh
xorriso -as mkisofs -iso-level 3 <original boot options without -V> -V "$VOLID" -o bayouos-19.8.3.iso <iso-tree>
```
    `-iso-level 3` is required because `airootfs.sfs` exceeds 4 GiB. Compare volume id and El Torito boot image table with the original.
21. **Step 8** loop-mount ISO, live squashfs, payload; run verification (section 8).
22. **Step 9** `split -b 1950000000 -a 2` into `bayouos-19.8.3.iso.part-aa`, `-ab`, ...; `sha256sum` ISO and parts into `SHA256SUMS`.

### 6.3 Verified build fixes included (local commits after v19.8.3)
| commit | fix |
|---|---|
| `c26d10a` | local PKGBUILD deps installed as root (no sudo in Bedrock stratum chroot, which shares `/etc/sudoers` from the payload root); makepkg without `-s`; stray `waydroid-1.6.3` db entry moved aside |
| `f380612` | `libgbm` -> `mesa` in local PKGBUILDs; dependency resolution via providers with preflight |
| `d543df8` | unowned pre-existing files (old Grok Bot) moved aside before `pacman -U` |
| `ad428ca` | pacman mirror download retries before archive fallback |
| `af24d8d` | Grok Bot 1.11.3 rotated out of signed apt index -> pinned PKGBUILD sha256 fallback (exit 3 only for verified-but-absent) |
| `c974cf0` | 4p removes reverse-dependency cascade (`purpose`, `kaccounts-integration`) unless protected; fetch openai-chatgpt sync db |
| `13eab83` | 4p protected-name regex must not match `breeze-cursors` |
| `0700fb9` | `APT_LISTBUGS_FRONTEND=none` for Debian stratum apt |
| `542c3b0` | step 7 `-iso-level 3`; `BAYOU_RESUME_STEP7` |
| `bb0cce2` | step 8 mounts `/dev`, `/proc`, `/sys` in strata; `--no-sandbox` for Electron/Claude checks; `BAYOU_RESUME_STEP8` |
| `2460d8c` | `dk_missing` defined outside steps 1–6 so resumed step 8 dependency check is real |

Also from v19.8.3 itself: chroot roots self-bound before system mounts (pacman CheckSpace), private mount namespace, mount sweep, `clean-workdir.sh`, Arch db refresh with full upgrade and archive fallback, Plasma/KDE removal, XFCE + LightDM.

### 6.4 Plasma removal list (`REMOVE_PKGS`)
```
ark aurorae bayouos-plasma-x11-session bluedevil breeze breeze-cursors
discover dolphin gwenview isoimagewriter k3b kactivitymanagerd kate kde-cli-tools
kdecoration kdesu kglobalacceld kio-extras kio-fuse kmenuedit knighttime kolourpaint
konsole kpipewire krunner kscreenlocker ksystemstats kwayland kwin kwin-x11
layer-shell-qt libkscreen libksysguard libplasma milou ocean-sound-theme okular
plasma-activities plasma-activities-stats plasma-desktop plasma-integration
plasma-keyboard plasma-nm plasma-pa plasma-workspace plasma5support polkit-kde-agent
powerdevil qqc2-breeze-style signon-kwallet-extension spectacle systemsettings union
xdg-desktop-portal-kde bayouos-theme-chromeos kaccounts-integration sddm
```
The protected-name regex (`13eab83`) matches whole name tokens only, so `breeze-cursors` (a removal target) is no longer mistaken for the protected `cursor` package. Explicitly protected: `kdeconnect`, the XFCE set, LightDM, mugshot, the local packages, `chatgpt-bin`, `muse-for-linux`, `calamares`, `bitwarden`, `bitwarden-cli`. (`kwallet`/`kwallet-pam` are no longer protected — owner ruling 2026-12-18; they are removed or disabled.)

---

## 7. Installer configuration (Calamares 3.4.2, live rootfs)

- Live boot: `bayouos-live-installer.service` (after `systemd-user-sessions.service`) runs Xorg on vt2 and `calamares -d`; tty1 root autologin shell; NetworkManager enabled; live `systemd-firstboot` masked.
- Branding `bayouos` (gator roundel logo, slideshow).
- Show sequence: welcome, locale, keyboard, partition, users, bayousignin, summary.
- Exec sequence: partition, mount, shellprocess@bayouos-unpackprep, unpackfs, shellprocess@bayouos-chrootprep, shellprocess@bayouos-bedrock, machineid, locale, keyboard, localecfg, fstab, users, bayousignin, shellprocess@bayouos-swap, shellprocess@bayouos-homesubvols, shellprocess@bayouos-snapper, initcpiocfg, initcpio, shellprocess@bayouos-initcpioall, displaymanager, networkcfg, hwclock, services-systemd, grubcfg, bootloader, shellprocess@bayouos-nowallet, shellprocess@bayouos-etcmirror, shellprocess@bayouos-passwdmerge, shellprocess@bayouos-chrootcleanup, umount; finished.
- Partition: GPT; ESP 2048 MiB at `/boot`, label `BAYOUOS_EFI`; btrfs root 100%; no installer swap.
- Mount: `@` -> /, `@home` -> /home, `@var` -> /var; swap subvolume `/@swap`; btrfs options `defaults,compress=zstd:1,noatime,space_cache=v2`.
- unpackfs: source `/usr/local/share/bayouos/bayouos-root.sfs` (squashfs).
- Users: password min length 8, pwquality `minlen=8`, `minclass=3`; wheel sudo; no autologin; hostname template `bayouos-${product}`.
- Display manager module: `displaymanagers: [lightdm]`.
- Services enabled: NetworkManager, firewalld, lightdm (mandatory); snapper-timeline.timer, snapper-cleanup.timer, bayouos-profile-select (optional).
- Bootloader: GRUB UEFI with fallback; kernel params `quiet`; GRUB timeout 5.
- Bedrock jobs: finalize (unix_chkpwd 4755, bedrock timeout 0, default `arch:/sbin/init`, Grok Bot present), swapfile = RAM, home subvolume ownership, snapper scoped to /home, initramfs for all kernels, nowallet (KWallet disabled in both etc layers), etc mirror into the Arch stratum etc, passwd/group merge of stratum system users (sddm-era fix, still merges lightdm and others), chroot cleanup.
- Default `shellprocess.conf` overridden to `/usr/bin/true` (bug #21).

Verify installer config in the finished ISO:
```sh
grep -n 'bayousignin\|walletconfig\|nowallet\|sddmtheme\|passwdmerge' <live>/etc/calamares/settings.conf
grep -n 'lightdm' <live>/etc/calamares/modules/displaymanager.conf <live>/etc/calamares/modules/services-systemd.conf
grep -n 'recommendedSize' <live>/etc/calamares/modules/partition.conf      # 2048MiB
```

---

## 8. Verification

### 8.1 After each major step
- Host: section 1.3.
- Sources: section 2.2.
- Input ISO: section 3.5.
- Steps 1–7 print `===== [patch-19.8.3] STEP n =====`; any failure stops the run and keeps the workdir.
- After step 6: `sha512sum -c airootfs.sha512` inside the ISO's `bayouos/x86_64/`.
- After step 7: volume id unchanged; El Torito table identical; multi-extent check:
```sh
xorriso -indev /big/out/bayouos-19.8.3.iso -find / -name airootfs.sfs -exec ls_l --
```

### 8.2 Step 8 checks (written to `outdir/VERIFY.txt`; result `RESULT: PASS`)
- `airootfs.sha512` valid.
- Arch stratum has every `XFCE_PKGS` package, including `xfce4-screenshooter` and `xfce4-taskmanager`:
```sh
chroot <arch> pacman -Q xfce4-screenshooter xfce4-taskmanager mugshot lightdm lightdm-gtk-greeter
```
- Retained packages present: `kdeconnect`, `bitwarden`, `bitwarden-cli`, local packages, `chatgpt-bin`, `muse-for-linux`. KWallet disabled: `kwallet`/`kwallet-pam` absent, or if present as a dependency, `Enabled=false` in `/etc/xdg/kwalletrc` and the skel `kwalletrc`, and no `pam_kwallet` lines in LightDM PAM files.
- No new missing dependencies (`pacman -Dk` vs baseline).
- No `REMOVE_PKGS` package still installed; old KDE autostart entries gone.
- Live login/profile files match the repo; KDE Connect indicator and profile selector match.
- LightDM service file present; `lightdm` user in passwd and group.
- Plasma sessions absent in Arch stratum and live rootfs.
- `xsessions/xfce.desktop`, `themes/ChromeOS-Dark/index.theme`, `xgreeters/lightdm-gtk-greeter.desktop`, Tela icon themes present; wallpaper present; xfce backdrop symlink points to the wallpaper.
- For Arch stratum and payload: LightDM enabled, profile unit, LightDM seat config, GTK greeter config, no `kdeglobals`, MIME defaults, helpers.rc, all xfconf channels (including `xfce4-keyboard-shortcuts.xml`), panel launchers, XDG wallpaper, sanitized defaults (no personal names, kcmshell, plasma, konsole, dolphin).
- Print Screen / System Monitor shortcut check:
```sh
for r in <arch> <payload>; do
  f=$r/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-keyboard-shortcuts.xml
  grep -F 'name="Print" type="string" value="xfce4-screenshooter"' "$f"
  grep -F 'name="&lt;Alt&gt;Print" type="string" value="xfce4-screenshooter -w"' "$f"
  grep -F 'name="&lt;Shift&gt;Print" type="string" value="xfce4-screenshooter -r"' "$f"
  grep -F 'value="xfce4-taskmanager"' "$f"
  test -x $r/usr/bin/xfce4-screenshooter && test -x $r/usr/bin/xfce4-taskmanager
done
```
- Versions: grok-bot 1.11.3, cursor 3.33.38, antigravity-ide 2.10.0, antigravity 2.39.0, muse-for-linux 0.1.0.r1.g55e6d58, chatgpt-bin 26.1212.42035-1; `[openai-chatgpt]` registered. Bitwarden present (`pacman -Q bitwarden bitwarden-cli`); 1Password absent (`pacman -Q 1password 1password-cli` fails).
- Claude Desktop executable in Debian stratum, version 19.28495.1, apt source and keyring present.
- Launch checks with `/dev`, `/proc`, `/sys` bound into both strata: `chatgpt --version` contains `26.1212.42035`; `claude-desktop --no-sandbox --version` contains `19.28495.1`; `electron --no-sandbox --version` succeeds; muse-for-linux launcher, `src/main.js`, desktop entry present.
- Desktop entries for cursor, antigravity-ide, antigravity, chatgpt, claude-desktop, muse-for-linux.
- No old Muse leftovers; no baked logins/state.
- `/opt/ai-cli/{codex,claude,antigravity,cursor-agent}` binaries executable.
- PIN helper 4755 root:root; sign-in module and plugin present; `bayouos-signin-apply` executable; live sign-in sequence valid (`bayousignin` + `bayouos-nowallet` in `settings.conf`, no `walletconfig`); KWallet disabled in live and payload layers (`Enabled=false`); no wallet PAM rules in LightDM; `signin-mode` = password; XFCE lock screen PAM present.
- Muse browser app: skeleton Desktop folder contains the Muse web-app launcher (`chromium --app=https://muse.ai`) next to the classic icons (My Computer, Networking, Internet, Trash Bin) and the DVD launcher.
- `bayouos-signin-apply` mode and idempotency test for password, pin, both, password.
- `unix_chkpwd` 4755 root:root in Arch stratum and live rootfs.

### 8.3 Final ISO
```sh
cd /big/out
sha256sum bayouos-19.8.3.iso
sha256sum -c SHA256SUMS
cat bayouos-19.8.3.iso.part-* | sha256sum        # must equal the ISO sha256
xorriso -indev bayouos-19.8.3.iso -pvd_info | grep 'Volume Id'
```
Install test: boot the ISO in UEFI (OVMF) or from USB, run Calamares, boot the installed system through GRUB, then check:
```sh
brl list                                   # arch bedrock debian
cat /etc/bayouos-release-patch             # BAYOUOS_PATCH_VERSION=19.8.3
systemctl is-active lightdm
echo $XDG_SESSION_DESKTOP                  # XFCE
pacman -Q xfce4-screenshooter xfce4-taskmanager
stat -c '%a %U:%G' /usr/bin/unix_chkpwd    # 4755 root:root
```
Press `Print`, `Alt+Print`, `Shift+Print` to confirm screenshots; press `Ctrl+Shift+Esc` to confirm Task Manager opens.
