# BayouOS 19.8.3 ISO patch

`patch-iso.sh` turns the published `bayouos-19.8.iso` into `bayouos-19.8.3.iso`
without rebuilding from scratch and without a VM. See [CHANGES.md](CHANGES.md)
for what changes.

## 19.8.3

Use a fresh workdir. Both chroots bind their own root before mounting system
directories so pacman can check free space. The installed desktop uses XFCE
on X11 and LightDM with the GTK greeter. Claw hardware defaults to Gamescope.
The live installer continues to run directly on Xorg.
AI desktop apps are updated to ChatGPT desktop `26.1212.42035-1` (bundles
ChatGPT + Codex), Claude Desktop `19.28495.1`, and Muse for Linux
`0.1.0.r1.g55e6d58-1` (pinned unofficial Electron wrapper for Meta Muse Web,
built after removing the 19.8 Muse Chromium web-app).

To discard a failed build, stop the patcher and run
`sudo distro/patch-19.8.3/clean-workdir.sh /path/to/old-work`.
This deletes the entire directory after detaching leftover mounts and checking
that none remain. Its basename must contain `work`. The cleaner refuses root,
the current home directory and mount points. Run `tests/test-mounts.sh` as an
ordinary user on a host with unprivileged user namespaces to test cleanup.

## Requirements

- An x86_64 Debian or Arch host, run as root, with network access
- Packages: `squashfs-tools xorriso libarchive-tools gzip zstd curl gpg git python3`
  (on Arch, `libarchive` provides `bsdtar`). `cosign` is optional and adds a
  sigstore check of Codex.
- Reserve **90 GB on the workdir filesystem** for the unpacked ISO, live
  system, payload, downloads and temporary build files. Reserve **40 GB on
  the outdir filesystem** for the ISO and a second copy in split parts. The
  script checks these estimates independently. If both paths share a volume,
  they draw from the same pool. Allow extra room for cached downloads.
  `SKIP_FREE_CHECK=1` bypasses both checks.
- Use a workdir that permits execution. The patcher extracts the verified
  AppImage there. The Arch stratum needs working pacman repositories and keys.
- Input: `bayouos-19.8.iso`, 15,604,318,208 bytes, sha256
  `3924420d7ff1ffae3e50f6b68f591bdd9e9d0b45bc13bd935d07140b0d2e07b4`.
  Join the release parts first: `cat bayouos-19.8.iso.part-* > bayouos-19.8.iso`.

## Usage

```sh
sudo distro/patch-19.8.3/patch-iso.sh bayouos-19.8.iso /big/work /big/out
```

Run it from a checkout of this branch. The script copies the PKGBUILDs from
`distro/aur/` and the changed installer files from `distro/archlive/airootfs/`.
It works out which files changed with
`git diff --name-only origin/main...HEAD -- distro/archlive/airootfs`. To pass
the list yourself, set `FILES="rel/path ..."` (paths relative to `airootfs/`).
`bayouos-bedrock-finalize.sh` and the required login and profile files are always copied. Paths that contain tailscale or
jellyfin are never copied. The patch edits the live Calamares `settings.conf`
in place and skips that path in the generic copy. It skips deleted source
files and installs the new sign-in and wallet modules directly.

Optional environment variables:

| var | effect |
|---|---|
| `FILES` | Lists the live-rootfs files to copy. Overrides the git diff. |
| `GPG_KEY` | Re-signs `airootfs.sfs`. Without it, the old `.sig` is removed and the image is left unsigned. |
| `SKIP_FREE_CHECK=1` | Skips both filesystem space checks. |

## What it does

Each step prints a `===== [patch-19.8.3] STEP n =====` line. Any error stops
the script, and a trap unmounts everything it mounted.

1. Checks the size and sha256 of the input ISO and the free space.
2. Extracts the ISO with `xorriso -osirrox`. Saves the boot options
   (`-report_el_torito as_mkisofs`) and the volume id.
3. Unpacks `airootfs.sfs` (the live system) and the install payload
   `/usr/local/share/bayouos/bayouos-root.sfs`. Records the original squashfs
   compressor, block size and zstd level for both so the re-squash reuses them.
4. Changes the payload's Arch stratum inside a chroot:
   - removes Bitwarden
   - refreshes the Arch databases once and performs a full system upgrade
     with XFCE, Xorg, WebP support and FUSE 2. Later installs reuse those
     databases. For direct repository installs, missing downloads come from
     the Arch Linux Archive with their exact filenames and detached signatures.
     Pacman verifies packages as usual.
   - builds and installs 1password, 1password-cli and grok-bot with `makepkg`.
     The build runs as a temporary system user `bayoubuild`, which is removed
     afterwards. The 1Password key fingerprint is checked first.
   - checks the Grok Bot 1.11.3 PKGBUILD pin against Cursor’s signed apt
     index and logs the digest in `VERIFY.txt`
   - installs Grok Build 2.0.21 and extracts the pinned 3.34.23 AppImage.
     Cursor retains the `agent` and `cursor-agent` commands.
   - writes a `pacman -Qkk` mode/owner report
   - repairs the setuid bits
   - installs the four AI CLIs in `/opt/ai-cli` and checks their versions with
     a throwaway HOME
   - builds and installs `bayouos-signin`, ensures `kwallet-pam` is present,
     and sets up password sign-in and KWallet in both payload etc layers.
     If the Arch stratum lacks Calamares, the script builds the vendored
     Calamares package for the plugin build and removes it afterwards.
     Step 4f also installs the live Calamares plugin, checks that Calamares
     is 3.4.x with Qt 6 and that the new binaries' dependencies resolve in
     the live rootfs, then patches the live installer sequence in place.
   - also builds and installs the desktop apps cursor 3.33.38,
     antigravity-ide 2.10.0 and antigravity 2.39.0 the same way (sha256 pins
     only; the vendors offer no signature for these files)
   - installs ChatGPT desktop (`chatgpt-bin` 26.1212.42035-1, a preview that
     bundles ChatGPT + Codex, about 1.6 GB installed) from OpenAI's Arch repo.
     It checks the sha256 pin, the key fingerprint and the detached signature on
     the host, then runs `pacman-key --add/--lsign-key` and `pacman -U` in the
     chroot. It registers `[openai-chatgpt]` for updates without another refresh.
   - removes the old 19.8 Muse Chromium web-app (see CHANGES.md) and records
     every removed path, then builds and installs Muse for Linux
     (`muse-for-linux` 0.1.0.r1.g55e6d58-1, pinned Electron wrapper for Meta
     Muse Web) via `makepkg` + `pacman -U`
   - removes Plasma and the old greeter after installing the replacement
     apps, preserves the wallpaper and checks dependencies with `pacman -Dk`
   - cleans up the build user, its sudoers entry, the build dir and the pacman
     cache, and restores resolv.conf
   - installs Claude Desktop (`claude-desktop` 19.28495.1, beta,
     Debian/Ubuntu only) with apt in a chroot of the **Debian stratum**. The
     chroot uses a temporary `policy-rc.d`. It checks the key fingerprint and
     the .deb sha256, and skips recommends. Cowork needs
     qemu/ovmf/virtiofsd and `kvm` group membership, which are not installed.
5. Installs LightDM settings, GTK themes, XFCE panel and application defaults
   in the payload. Removes leftover Plasma sessions from both images. Updates
   the live installer files, sets `unix_chkpwd` to 4755 and records the patch
   version in `/etc/bayouos-release-patch`.
6. Re-squashes both images with their original options. Regenerates
   `airootfs.sha512`.
7. Rebuilds the ISO by replaying the original `as_mkisofs` boot options. The
   `--interval:` references still read the boot images from the original ISO,
   so keep that file in place. Checks that the volume id and the El Torito boot
   table match the original.
8. Loop-mounts the new ISO and checks it. The results go to `outdir/VERIFY.txt`.
   This covers the versions, `.desktop` entries and chroot `--version`/launch
   checks of the desktop apps (`chatgpt`, `claude-desktop`, `electron` +
   `muse-for-linux` files), the list of removed old Muse paths with a check
   that none remain (while keeping `muse-for-linux`), and a check that no app
   logins or state exist under `/root` or `/etc/skel`.
   It checks the Arch XFCE packages, dependencies, LightDM settings, themes, wallpaper,
   panel launchers, sanitized channels and Grok Build files. It checks the sign-in files and installer sequence, both KWallet
   configurations, the scripts' syntax, and the setuid bits for the PIN
   helper and `unix_chkpwd`. It applies each PAM mode twice in a temporary
   copy and fails if the rules are wrong or the second run changes them.
9. Splits the ISO into 1,950,000,000-byte parts (`bayouos-19.8.3.iso.part-aa`,
   `-ab`, …) and writes `SHA256SUMS` for the ISO and every part.

Outputs in `outdir`:

- `bayouos-19.8.3.iso` and its parts
- `SHA256SUMS`
- `VERIFY.txt`
- `pacman-Qkk-report.txt`

## KDE Wallet

The ISO enables KWallet and the Secret Service API on new installs. In
Password mode, the login password is the wallet key. In PIN and Both modes,
PAM derives the user's wallet key from the per-machine secret in
`/etc/bayouos/wallet-master-key` (root-only, mode `0600`). That avoids an
empty wallet key and lets PAM open the wallet for either sign-in credential.
The user's session can retrieve its own wallet key, so KWallet offers no
protection against someone who has access to that session or to root.
KWallet is disabled in the live session to avoid prompts because live
session data is ephemeral. Existing installs are not changed.

## Sign-in choice

Choose a mode on the Calamares Sign-in page after setting the account
password. Installs that skip Calamares use Password mode.

| Mode | LightDM and lock screen | sudo and polkit |
| --- | --- | --- |
| Password | Password | Password |
| PIN | PIN or password | PIN or password |
| Both (Password and PIN) | PIN or password | Password |

The password always works as a fallback, including during a PIN lockout.
The root-owned setuid helper `/usr/lib/bayouos/bayouos-pin-chkpwd` checks the
PIN against a yescrypt hash in `/etc/bayouos/pin/<user>` (root-owned, mode
`0600`). Five failed PIN attempts lock PIN verification for 300 seconds.
The PIN is never passed in command arguments, stored in Calamares
GlobalStorage, or written to logs.

To change a PIN, use a private file containing one line of 4–12 digits.
Run the command from an Arch-stratum shell (`strat arch bash` opens one).
Replace `USER` with the account name and `pinfile` with the file path.

```sh
sudo /usr/lib/bayouos/bayouos-pin-chkpwd --set USER < pinfile
```

To switch modes, edit `/etc/bayouos/signin-mode` to contain `password`,
`pin`, or `both`. When entering PIN or Both for the first time, set a PIN
with the command above and create the machine wallet key with
`sudo /usr/lib/bayouos/bayouos-pin-chkpwd --init-wallet-key`. Apply the mode
to both Bedrock etc layers.

```sh
sudo /usr/lib/bayouos/bayouos-signin-apply /etc
sudo install -m 0644 /etc/bayouos/signin-mode /bedrock/strata/arch/etc/bayouos/signin-mode
sudo /usr/lib/bayouos/bayouos-signin-apply /bedrock/strata/arch/etc
```

## Notes

- The OS version strings are not changed. `/etc/bayouos-release-patch` (in both
  the live system and the installed system) records `19.8.3` and the patch date.
- Claude Code is installed root-owned for all users, so it cannot update itself.
  `/etc/profile.d/bayouos-ai-cli.sh` sets `DISABLE_AUTOUPDATER=1`. Updates ship
  with BayouOS releases.
- No logins, tokens or config for the AI CLIs are added to the image. The
  script fails if anything appears under `/root` or `/etc/skel`.
- Desktop apps: see the table in CHANGES.md for each app's version, source and
  verification. Cursor and both Antigravity apps are protected by sha256 pins
  only. ChatGPT is signature-verified. Claude Desktop goes through apt's
  signed-repo chain and is also sha256-pinned.
- Downloads in `workdir/dl` are re-verified on every run.
