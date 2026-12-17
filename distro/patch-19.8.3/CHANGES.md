# BayouOS 19.8.3 changes

- Refresh Arch databases once in STEP 4x and upgrade installed repository
  packages with XFCE. Retry missing packages and signatures from the Arch
  Linux Archive before letting pacman verify and install them.
- Make chroot roots private, detach nested mounts on exit and sweep the
  workdir for leftovers. Add `clean-workdir.sh` for discarding failed builds
  and limit recursive deletions to one filesystem.
- Re-exec `patch-iso.sh` in a private mount namespace (`unshare --mount
  --propagation slave`) so no mount reaches the host or Bedrock strata and
  all are dropped when the process exits, even on SIGKILL.
- Bind the Arch and Debian chroot roots before mounting system directories.
  This gives pacman a mount point for its cache space check.
- Replace Plasma and SDDM with XFCE on X11 and the LightDM GTK greeter.
  Keep KWallet, KDE Connect, the BayouOS wallpaper and the AI tools.
  Check Arch dependencies after removal and again on the finished image.
- Add GTK desktop utilities, Mugshot and XFCE file associations. The live
  installer runs directly on Xorg. First boot selects XFCE on desktops and
  Gamescope on Claw devices.
- Apply the selected sign-in mode to LightDM and the XFCE screensaver.
  Keep wallet unlock on both the password and PIN login paths.
- Update ChatGPT desktop (`chatgpt-bin`) to `26.1212.42035-1` (latest official
  OpenAI "ChatGPT for Linux" preview, bundling ChatGPT + Codex; sha256-pinned
  and detached-signature verified with key
  `3BFA0E4AE8B8CC16A2D9BA684A3B4A566C4660E4`).
- Update Claude Desktop (`claude-desktop` in the Debian stratum) to
  `19.28495.1` (latest official Anthropic Linux beta; apt-verified and
  .deb sha256-pinned).
- Add Muse for Linux (`muse-for-linux` `0.1.0.r1.g55e6d58-1`), a pinned
  unofficial Electron wrapper for Meta Muse Web
  (`itonia149/muse-for-linux` commit `55e6d5842cf82b6e5af47f8f549412d91fd10f59`),
  built from `distro/aur/muse-for-linux/PKGBUILD` after removing the 19.8 Muse
  Chromium web-app. Step 8 verifies `--version` for `chatgpt`, `claude-desktop`,
  and `electron`, plus the `muse-for-linux` launcher, `src/main.js`, and
  `.desktop` entry.

# BayouOS 19.8.2 changes (compared with 19.8)

## XFCE on X11

- Both the live installer and new desktop installations use XFCE on X11.
  SDDM retains the live autologin user and uses the ChromeOS theme. The
  first-boot desktop profile now selects XFCE. The Claw Gamescope branch
  remains intact. Plasma packages and KWallet stay installed. Only the
  Plasma session entries and confirmed unowned X11 launchers are removed.
- The December 15 snapshot supplies ChromeOS-Dark, Tela, Tela-dark and
  Tela-light. The icon archive excludes protected names and stale caches.
  GTK rebuilds the caches when available. Xfwm keeps its Default theme.
- The 13 xfconf channels and four panel launchers go into each skeleton.
  The directory menu defaults to the new user's home. Whisker opens
  `kcmshell6 kcm_users`. The screensaver locks after 30 idle minutes.
  The sign-in helper now applies the selected PIN mode to XFCE Screensaver
  wherever its PAM stack exists.
- The DP-2 and HDMI-1 workspace assignments remain in the skeleton and
  XDG desktop defaults. For unrecognized monitors, xfdesktop falls back
  to its [default image](https://raw.githubusercontent.com/xfce-mirror/xfdesktop/master/meson_options.txt).
  The patch links `/usr/share/backgrounds/xfce/xfce-x.svg` to the BayouOS
  alligator WebP and installs the WebP loader. An xfdesktop upgrade may
  replace this link. Missing wallpaper stops the patch.
- KDE Connect starts its indicator in XFCE where installed. A hidden
  daemon entry in the skeleton suppresses duplicate startup.

## Lock screen fix
- The installed system could not unlock the screen because `unix_chkpwd` had
  lost its setuid bit. It is set back to `4755 root:root` in the installed
  system's Arch stratum (and in `/usr` of the payload if it exists there) and
  in the live rootfs.
- The installer's `bayouos-bedrock-finalize.sh` (this branch's version, which
  has the lock fix) and the other files this branch changed under
  `distro/archlive/airootfs` are copied into the live rootfs.

## KDE Wallet

- New installs enable KWallet and its Secret Service API. In Password mode,
  KWallet uses the login password and PAM opens the wallet at login.
- In PIN and Both modes, the wallet opens with a per-user key derived from a
  per-machine secret stored in `/etc/bayouos/wallet-master-key` (root-only,
  mode `0600`). This avoids an empty wallet key and lets either credential
  unlock the wallet. The user's session can retrieve its own wallet key, so
  the wallet offers no protection against someone with access to that session
  or to root.
- KWallet is disabled in the live session to suppress wallet prompts. Live
  session data is ephemeral. Existing installs are not changed by this ISO patch.

## Sign-in choice

Calamares offers Password, PIN, and Password and PIN (Both) after account
creation. Installs that skip Calamares default to Password.

| Mode | SDDM and lock screen | sudo and polkit |
| --- | --- | --- |
| Password | Password | Password |
| PIN | PIN or password | PIN or password |
| Both | PIN or password | Password |

The account password always works as a fallback. PAM uses
`/usr/lib/bayouos/bayouos-pin-chkpwd`, a root-owned setuid helper, to verify
the PIN against a yescrypt hash in `/etc/bayouos/pin/<user>` (root-owned,
mode `0600`). Five failed PIN attempts lock PIN verification for 300 seconds.
The PIN is never passed in command arguments, stored in Calamares
GlobalStorage, or written to logs.

Change a PIN with `sudo /usr/lib/bayouos/bayouos-pin-chkpwd --set USER < pinfile`.
To switch modes, set `/etc/bayouos/signin-mode` to `password`, `pin`, or
`both` and run `sudo /usr/lib/bayouos/bayouos-signin-apply /etc`. See
[the patch README](README.md#sign-in-choice) for the Bedrock layers and first-time
PIN setup.

## Live first-boot setup
- Step 5 of `patch-iso.sh` masks `systemd-firstboot.service` in the live rootfs
  by linking `etc/systemd/system/systemd-firstboot.service` to `/dev/null`.
  The GitHub API cannot push the repository copy as a symlink, so the patch
  creates the mask directly in the live tree.

## Setuid/setgid repair
These are fixed only where the file exists. For the files in the second item,
only when the setuid bit is missing:
- `unix_chkpwd`: 4755 root:root
- `su sudo passwd mount umount newgrp chsh chfn gpasswd pkexec fusermount3
  newuidmap newgidmap`: 4755 root:root
- `/usr/lib/polkit-1/polkit-agent-helper-1`: 4755 root:root
- `/usr/lib/dbus-daemon-launch-helper`: 4750 root:dbus

The output of `pacman -Qkk` (mode/owner mismatches) is saved as
`pacman-Qkk-report.txt`.

## Bitwarden replaced by 1Password
- Removed: the `bitwarden` and `bitwarden-cli` packages, the
  `com.bitwarden.desktop` flatpak, and any leftover `bw`,
  `bitwarden-desktop`, `/opt/Bitwarden` and `.desktop` launchers.
- Added: **1password 8.12.48**. It is checked with the sha256 pin and the
  makepkg PGP check (key `3FEF9748469ADBE15DA7CA80AC2D62742012EA22`). The
  polkit policy owners fall back to `unix-group:wheel`.
- Added: **1password-cli (op) 2.43.0**, checked with the same pin and key.

## Grok Bot 1.11.3
- The fixed 1.11.3 .deb URL is in `distro/aur/grok-bot`. The patch obtains
  its digest from Cursor’s signed amd64 Packages index, verifies the index
  against InRelease with key `380FF4BCDC34A4BD92A3565342A1772E62E492D6`,
  and pins the result in the staged PKGBUILD. This requires the version
  to remain in the index.
- XFCE starts `/usr/local/bin/grok-bot-keepalive` through XDG autostart
  with KWallet 6. No systemd user unit is enabled.

## Grok Build

- The unified TUI 2.0.21 installs at `/opt/grok-build/agent-host-2.0.21`.
  The uncompressed binary must match [xAI’s SHA-256](https://x.ai/cli/unified/agent-host-2.0.21-linux-x86_64.sha256).
  Use `grok` or, if free, `gork`. Cursor CLI keeps `agent` and `cursor-agent`.
- The Agents Window 3.34.23 launcher uses the extracted AppRun under
  `/opt/grok-build-desktop/squashfs-root`. The SHA-256-pinned AppImage
  remains alongside it with FUSE 2 available. Cursor 3.33.38 also labels
  its own launcher Grok Build, so both entries can appear in the menu.
- The image scan includes `.grok`, `.grok-build` and Grok configuration
  directories under root and the skeleton. No account setup is included.

## AI desktop apps
No logins, tokens or app config are added. The script fails if `.cursor`,
`.config/Cursor`, `.antigravity`, `.config/Antigravity*`, `.config/ChatGPT` or
`.config/Claude` appears under `/root` or `/etc/skel` of any stratum.

| app | version | source | where | verification |
|---|---|---|---|---|
| Cursor | 3.33.38 (`cursor`) | official .deb from downloads.cursor.com, built by `distro/aur/cursor` | Arch stratum, `/usr/share/cursor`, `/usr/bin/cursor` | sha256 pin only |
| Antigravity IDE | 2.10.0 (`antigravity-ide`) | official tarball from antigravity.google, `distro/aur/antigravity-ide` | Arch stratum, `/opt/antigravity-ide`, `/usr/bin/antigravity-ide` | sha256 pin only |
| Antigravity | 2.39.0 (`antigravity`) | official tarball (antigravity-hub), `distro/aur/antigravity` | Arch stratum, `/opt/antigravity`, `/usr/bin/antigravity-app` | sha256 pin only |
| ChatGPT | 26.1204.51411-1 (`chatgpt-bin`) | OpenAI's Arch repo (persistent.oaistatic.com) | Arch stratum | sha256 pin + detached signature, key `3BFA0E4AE8B8CC16A2D9BA684A3B4A566C4660E4` (pacman-key lsign'd) |
| Claude | 18.57950.2 (`claude-desktop`) | Anthropic's apt repo (downloads.claude.ai) | Debian stratum | apt signature chain (key `31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE`) + .deb sha256 pin |

- **Cursor and Antigravity have no signature for the downloaded file.** Cursor
  signs its apt repo, but that signature does not cover a standalone .deb. Only
  the sha256 pins protect these files.
- Cursor 3.33.38 calls its desktop entry **"Grok Build"** and also ships a
  `grok-build` binary (`/usr/bin/grok-build`) with completions. Both are kept
  as the vendor ships them. The Debian-only AppArmor profile and
  `/etc/sysctl.d/50-cursor.conf` (every line commented out) are left out.
- Antigravity (the app) installs as `/usr/bin/antigravity-app`, because
  `antigravity` is already the Antigravity CLI. Its icon is the `.ico` from
  the tarball. Its built-in self-updater cannot write to the root-owned
  `/opt/antigravity`; updates ship with BayouOS.
- **ChatGPT for Linux is a preview** and takes about 1.6 GB once installed.
  OpenAI's repo is registered the way `install-arch.sh` does it
  (`/etc/pacman.d/openai-chatgpt.conf`, `SigLevel = Required DatabaseRequired
  TrustedOnly`), so a normal `pacman -Syu` updates it. The patch does not run
  `-Syu`.
- **Claude Desktop for Linux is a beta and Anthropic supports only
  Debian/Ubuntu**, so it is installed with apt in the Debian stratum. Bedrock
  shares its desktop entry. The apt source
  (`/etc/apt/sources.list.d/claude-desktop.list`) and keyring stay, so
  `apt upgrade` in the Debian stratum updates it. Recommends were skipped:
  **Cowork needs qemu, ovmf, virtiofsd and the user in the `kvm` group, none
  of which are installed.**

## Muse removed
Muse, the Chromium web-app launcher added in 19.8, is removed with the
owner's approval. The patch removes launchers, `.desktop` files, autostart
entries, icons and systemd units named `muse` or `muse-…`/`muse_…`/`muse.…`,
and `.desktop` files whose `Exec=` has the word `muse` or whose `Name=` is
`Muse`. It checks the payload, the Arch and Debian strata, the live rootfs,
`/etc/skel` and any `/home/*`. Any `muse*` pacman package is removed. Unrelated
names such as `museum` are not touched. The list of removed paths is in
`VERIFY.txt`.

## AI coding CLIs
- Installed in `/opt/ai-cli/` and linked from `/usr/local/bin`.
- Owned by the Arch stratum.
- No config, logins or tokens are added.

| CLI | version | commands | verification |
|---|---|---|---|
| Codex CLI | 0.175.0 | `codex` | sha256 pin; sigstore bundle via cosign when available (GitHub Actions OIDC, `openai/codex`) |
| Claude Code | 2.1.332 (stable) | `claude` | sha256 pin; GPG-signed manifest (key `31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE`) whose linux-x64 checksum must match |
| Antigravity CLI | 1.5.27 | `agy`, `antigravity` | sha512 from the official auto-updater manifest (unsigned upstream) |
| Cursor CLI | 2026.12.04-3564be9 | `cursor-agent`, `agent` | sha256 from the official install script (unsigned upstream) |

- Each CLI's `--version` is checked in a chroot against its pin.
- `/etc/profile.d/bayouos-ai-cli.sh` adds `/usr/local/bin` to PATH and sets
  `DISABLE_AUTOUPDATER=1`, because the root-owned install cannot update itself.

## Image
- `/etc/bayouos-release-patch` records 19.8.2 and the date.
- The volume id and boot setup are the same as 19.8.
- `airootfs.sha512` is regenerated.
- `airootfs.sfs.sig` is re-signed only if `GPG_KEY` is given. Otherwise it is
  removed.
- Tailscale and Jellyfin paths are excluded from the desktop changes.
