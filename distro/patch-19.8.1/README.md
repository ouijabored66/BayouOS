# BayouOS 19.8.1 ISO patch

`patch-iso.sh` turns the published `bayouos-19.8.iso` into `bayouos-19.8.1.iso`
without rebuilding from scratch and without a VM. See [CHANGES.md](CHANGES.md)
for what changes.

## Requirements

- An x86_64 Debian or Arch host, run as root, with network access
- Packages: `squashfs-tools xorriso libarchive-tools zstd curl gpg git`
  (on Arch, `libarchive` provides `bsdtar`). `cosign` is optional and adds a
  sigstore check of Codex.
- About **150 GB** free in the workdir. The script refuses to start with less
  unless you set `SKIP_FREE_CHECK=1`.
- Input: `bayouos-19.8.iso`, 15,604,318,208 bytes, sha256
  `3924420d7ff1ffae3e50f6b68f591bdd9e9d0b45bc13bd935d07140b0d2e07b4`.
  Join the release parts first: `cat bayouos-19.8.iso.part-* > bayouos-19.8.iso`.

## Usage

```sh
sudo distro/patch-19.8.1/patch-iso.sh bayouos-19.8.iso /big/work /big/out
```

Run it from a checkout of this branch. The script copies the PKGBUILDs from
`distro/aur/` and the changed installer files from `distro/archlive/airootfs/`.
It works out which files changed with
`git diff --name-only origin/main...HEAD -- distro/archlive/airootfs`. To pass
the list yourself, set `FILES="rel/path ..."` (paths relative to `airootfs/`).
`bayouos-bedrock-finalize.sh` is always copied. Paths that contain tailscale or
jellyfin are never copied.

Optional environment variables:

| var | effect |
|---|---|
| `FILES` | Lists the live-rootfs files to copy. Overrides the git diff. |
| `GPG_KEY` | Re-signs `airootfs.sfs`. Without it, the old `.sig` is removed and the image is left unsigned. |
| `SKIP_FREE_CHECK=1` | Skips the 150 GB free-space check. |

## What it does

Each step prints a `===== [patch-19.8.1] STEP n =====` line. Any error stops
the script, and a trap unmounts everything it mounted.

1. Checks the size and sha256 of the input ISO and the free space.
2. Extracts the ISO with `xorriso -osirrox`. Saves the boot options
   (`-report_el_torito as_mkisofs`) and the volume id.
3. Unpacks `airootfs.sfs` (the live system) and the install payload
   `/usr/local/share/bayouos/bayouos-root.sfs`. Records the original squashfs
   compressor, block size and zstd level for both so the re-squash reuses them.
4. Changes the payload's Arch stratum inside a chroot:
   - removes Bitwarden
   - builds and installs 1password, 1password-cli and grok-bot with `makepkg`.
     The build runs as a temporary system user `bayoubuild`, which is removed
     afterwards. The 1Password key fingerprint is checked first.
   - writes a `pacman -Qkk` mode/owner report
   - repairs the setuid bits
   - installs the four AI CLIs in `/opt/ai-cli` and checks their versions with
     a throwaway HOME
   - cleans up the build user, its sudoers entry, the build dir and the pacman
     cache, and restores resolv.conf
5. Changes the live rootfs: sets `unix_chkpwd` to 4755, copies the branch's
   installer files, and writes `/etc/bayouos-release-patch`.
6. Re-squashes both images with their original options. Regenerates
   `airootfs.sha512`.
7. Rebuilds the ISO by replaying the original `as_mkisofs` boot options. The
   `--interval:` references still read the boot images from the original ISO,
   so keep that file in place. Checks that the volume id and the El Torito boot
   table match the original.
8. Loop-mounts the new ISO and checks it. The results go to `outdir/VERIFY.txt`.
9. Splits the ISO into 1,950,000,000-byte parts (`bayouos-19.8.1.iso.part-aa`,
   `-ab`, …) and writes `SHA256SUMS` for the ISO and every part.

Outputs in `outdir`:

- `bayouos-19.8.1.iso` and its parts
- `SHA256SUMS`
- `VERIFY.txt`
- `pacman-Qkk-report.txt`

## Notes

- The OS version strings are not changed. `/etc/bayouos-release-patch` (in both
  the live system and the installed system) records `19.8.1` and the patch date.
- Claude Code is installed root-owned for all users, so it cannot update itself.
  `/etc/profile.d/bayouos-ai-cli.sh` sets `DISABLE_AUTOUPDATER=1`. Updates ship
  with BayouOS releases.
- No logins, tokens or config for the AI CLIs are added to the image. The
  script fails if anything appears under `/root` or `/etc/skel`.
- Downloads are cached in `workdir/dl` and re-verified on every run.
