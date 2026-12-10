# BayouOS 19.8.1 changes (compared with 19.8)

## Lock screen fix
- The installed system could not unlock the screen because `unix_chkpwd` had
  lost its setuid bit. It is set back to `4755 root:root` in the installed
  system's Arch stratum (and in `/usr` of the payload if it exists there) and
  in the live rootfs.
- The installer's `bayouos-bedrock-finalize.sh` (this branch's version, which
  has the lock fix) and the other files this branch changed under
  `distro/archlive/airootfs` are copied into the live rootfs.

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

## Grok Bot 1.10.0
- Built from `distro/aur/grok-bot` and checked with the sha256 pin.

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
- `/etc/bayouos-release-patch` records 19.8.1 and the date.
- The volume id and boot setup are the same as 19.8.
- `airootfs.sha512` is regenerated.
- `airootfs.sfs.sig` is re-signed only if `GPG_KEY` is given. Otherwise it is
  removed.
- Tailscale, Jellyfin, the desktop look and the default apps are unchanged.
