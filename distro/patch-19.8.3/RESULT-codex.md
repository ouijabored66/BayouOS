# BayouOS 19.8.3 result

- Updated `patch-iso.sh`, desktop assets, README and CHANGES. Both chroots now self-bind before system mounts and unwind in reverse order. All Arch package transactions are inside the mounted window. CheckSpace and the fresh-workdir guard remain enabled.
- Step 4p filters all 57 removal targets against installed packages. It protects XFCE, KDE Connect and KWallet and saves the wallpaper owned by the old theme. Dependency checks run after removal and in Step 8 alongside package, executable, login and desktop checks.
- Updated Calamares modules, settings, scripts and first-boot profile selection under `archlive/airootfs`. The patch also edits the live sequence in place. Removed the obsolete theme job, theme archive and session hook. The Claw branch keeps Gamescope and its service choices, omitting the removed keyboard's KWin setting.
- Updated `aur/bayouos-signin` to 1.0-3, including checksums, documentation, stock LightDM PAM and tests. Existing legacy PAM services remain supported when present.

## Checks and limits

Bash syntax, requested ShellCheck checks, package source hashes, xfconf XML and embedded Python syntax passed. The 31 non-root PAM editing checks passed in a temporary tree. Temporary installer and hardware fixtures exercised mirroring, account merging, wallet wiring and desktop/Claw selection with privileged operations mocked. The full suite requires root, creates users and compiles helpers, so it was skipped.

The requested legacy-name search found only removal targets, stale file and Calamares cleanup, rejection checks and release history. The personal-name search was empty. Application file lists were unavailable for the MIME defaults, so these use the brief's names and `xfce4-terminal.desktop` for the terminal scheme.

The Git index was read-only and the escalation request failed. The directory move is unstaged. No build, patcher run, commit or push. Package resolution, boot, greeter rendering and real authentication remain untested.
