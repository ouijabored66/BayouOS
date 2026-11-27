# BayouOS distro tree

`archlive/` is an archiso profile (releng-shaped) for the live ISO.
The installed system is the mutable Bedrock design: Arch stratum
plus a native Debian sid stratum. See `bedrock/`.

## M2 pipeline (host-side; the sandbox cannot run it)

1. `aur/build-aur.sh` — verify pins (`aur/PINNED`) and build the AUR
   packages with makepkg (non-root). Today: `calamares` 3.4.2-2.
   Output: `archlive/custompkgs/` + `bayouos-local` repo db
   (gitignored build artifact).
2. `bedrock/build-woven-root.sh [workdir]` — build the install
   payload in KVM VMs: pacstrap the profile package set, hijack +
   `brl fetch debian` sid (M0-proven), squash to
   `archlive/airootfs/usr/local/share/bayouos/bayouos-root.sfs`
   (gitignored, ~1 GB). Needs KVM, qemu, OVMF, sudo, python3.
3. `build-iso.sh [workdir]` — runs step 1, checks the payload,
   stages a profile copy with the `[bayouos-local]` repo stanza,
   then `mkarchiso` (sudo) exactly the M1 way: official repos only,
   mirrors + curl-resume hardening in the profile `pacman.conf`.

The installer is Calamares (`etc/calamares/` in the overlay):
partition (GPT: 512 MiB ESP + Btrfs rest) → mount (@, @home, @var
per spec §7.1) → unpackfs (woven payload) → bedrock-finalize →
users (password path, spec §7.3) → per-user subvolumes + swapfile
(= RAM) → snapper scoped to /home → GRUB. PIN is NOT shipped; see
`PIN-DECISION.md` for the ouijabored66 decision point.

UEFI boot proof uses OVMF (`/usr/share/OVMF/OVMF_CODE_4M.fd`). The
live system writes `BAYOUOS-M1-LIVE` to ttyS0.
