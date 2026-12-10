# 1Password (desktop app + CLI)

`distro/aur/1password` and `distro/aur/1password-cli` are built by makepkg
at image time from the official 1Password downloads; no binaries are
vendored in git.

- App 8.12.48: `downloads.1password.com/linux/tar/stable/x86_64/1password-8.12.48.x64.tar.gz`
  plus its detached `.sig`; both pinned by sha256, and makepkg verifies the
  signature via `validpgpkeys`.
- CLI 2.43.0 (latest stable): `cache.agilebits.com/dist/1P/op2/pkg/v2.43.0/op_linux_amd64_v2.43.0.zip`,
  pinned by sha256; the zip's `op.sig` is verified against `op` in `check()`.
- Both signatures were verified Good against the 1Password code signing key
  `3FEF9748469ADBE15DA7CA80AC2D62742012EA22` (`gpg --recv-keys` it, then
  `gpg --verify <sig> <file>`). Repeat this on every bump.

## Upgrading a 19.8 payload

Build 19.8 had Bitwarden 2026.3.1-2 and bitwarden-cli 2026.2.0-1 patched in by
hand. The ISO payload step must remove them before installing 1Password:

    pacman -Rns --noconfirm bitwarden bitwarden-cli
    rm -f /usr/bin/bw /usr/bin/bitwarden-desktop

and also drop any leftover `bitwarden-desktop` files (e.g.
`/usr/share/applications/bitwarden*.desktop`, `/opt/Bitwarden`).
