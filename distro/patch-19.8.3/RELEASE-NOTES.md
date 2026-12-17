**BayouOS 19.8.3 Release Notes**

BayouOS 19.8.3 turns BayouOS into a dedicated AI desktop. It moves to a lighter XFCE desktop and comes with the major AI assistants and coding tools already installed, with no accounts or logins baked in.

**New desktop: XFCE on X11**
- Plasma and KDE are removed, and XFCE is now the only desktop on both the live USB and new installs.
- The LightDM login screen replaces SDDM.
- It has a ChromeOS-style look with ChromeOS-Dark and Tela icons, plus the BayouOS alligator wallpaper.
- The profile button in the Whisker menu now opens Mugshot so you can edit your picture and details.
- The screen locks after 30 idle minutes.
- KWallet and KDE Connect stay, and KDE Connect works in XFCE.
- The Claw handheld still boots to Gamescope.

**AI apps included**
- Grok Bot 1.11.3 starts automatically when you log in.
- Grok Build comes as both the TUI (`grok`) and the Agents Window.
- ChatGPT for Linux 26.1212 is the official OpenAI preview and includes Codex.
- Claude Desktop 19.28495 is the official Anthropic Linux beta.
- Muse for Linux is an unofficial wrapper for Meta's Muse web app.
- Cursor, Antigravity and the Antigravity IDE are included.
- The coding CLIs are Codex, Claude Code, Antigravity (`agy`) and Cursor CLI.
- 1Password and its `op` CLI replace Bitwarden.

**Sign-in and security**
- The installer lets you choose how to sign in: Password, PIN, or both.
- The bug that stopped the lock screen from unlocking is fixed.
- KWallet now opens at login whether you use a password or a PIN.
- Broken permissions on system tools like sudo and polkit are repaired.

**Under the hood**
- Every app download is checked against a pinned checksum, and against the publisher's signature where one exists.
- The image contains no personal data, logins or tokens.
- The live USB boots straight into the installer.
- The ISO build process is more reliable, with fixes for disk-space checks, missing packages and leftover mounts.

**Known notes**
- ChatGPT for Linux is a preview and Claude Desktop is a beta. Claude's Cowork and computer use features don't work on Linux yet.
- Apps installed into system folders update with BayouOS releases, not by themselves.

Download: SourceForge (link coming once the ISO is verified).
