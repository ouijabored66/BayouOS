# BayouOS BUILD-LOG — Muse Code builder on pikadesktop

## 2026-11-26 ~19:00 UTC — Start, spec read, recon

- Read `bayouos-spec.md` (v1.0) and `build-spec.md` (v0.3) completely before acting.
- Scope tonight: M0 first (gates everything), then M1 only if M0 passes, M2/M3 only if M1 passes.
- Workspace: `~/bayouos/` (391 GB free, 16 cores, 31 GB RAM per spec; host is PikaOS 4).
- Git repo exists at `~/bayouos/.git` but has **zero commits** — will commit definitions before building (spec §9).

### Environment deviations from the brief (verified, not assumed)
- `sudo -n true` FAILS: `sudo: The "no new privileges" flag is set` — no host root, so no `apt install`.
  Plan: userland tooling only (`apt-get download` + `dpkg-deb -x` under `~/bayouos/`).
- `/dev/kvm` absent (CPU has `svm` flag, but no device node and no root to create/load it).
  Plan: QEMU TCG (software emulation) instead of KVM. Slow but functional for the spike.
- `qemu-system-x86_64` NOT installed (only `qemu-img/qemu-nbd` from qemu-utils). No OVMF on host.
  Plan: fetch .debs into workspace and run extracted binaries; SeaBIOS from the qemu package covers
  M0 (UEFI/OVMF needed only for M1 ISO boot proof).
- Network: raw sockets blocked (`ping` fails), but HTTPS via proxy works (`curl https://archlinux.org` → 200).
  All fetches must go through the proxy (http/https only).

### Plan for M0
1. Userland `qemu-system-x86_64` under `~/bayouos/.tools/`.
2. Minimal Arch (Btrfs) VM on a qcow2 disk under `~/bayouos/m0/`, installed via arch-bootstrap/pacstrap equivalent.
3. Bedrock hijack + `brl fetch debian` (sid) in the VM.
4. Hand-rolled ArkDep-style deployment layout (say so in log if ArkDep itself fights the VM).
5. Second deployment + switch + reboot; verify `brl list`, pacman, apt .deb-only install, ro-root on both sides.

## Restart — 2026-11-26 20:00 CST (Lumen)

Previous session stalled silently (~85 min, no output, 0% CPU) and was stopped at ouijabored66's direction. Builder relaunched with the same brief; log-before-each-stage instruction added.

## 2026-11-27 02:00 UTC — M0 START (builder session 01a21abb)

- Read `BRIEF.md` completely (incl. Lumen Correction 2026-11-26 18:36) and `bayouos-spec.md` v1.0 fully before acting. Scope: M0 first, gates everything; M1 only if M0 passes; M2/M3 only if M1 passes. Boundaries: VM + `~/bayouos/` only, no host-OS modification beyond build tooling, no physical disks/Claw/Windows, no host reboot.
- Env verification (this session, sandboxed — outputs, not assumptions):
  - `date -u` = 2026-11-27 02:00 UTC.
  - `sudo -n true` FAILS: `The "no new privileges" flag is set` (exit 1). Matches prior run's finding; brief's apt pre-approval cannot execute without sudo in this sandbox. Plan: userland tooling (`.deb` extract under `~/bayouos/.tools/`); escalated apt only if user approves.
  - `/dev/kvm` NOT visible in this sandbox's /dev (only core/fd/full/null/ptmx/pts/random/shm/stderr/stdin/stdout/tty/urandom/zero). BUT host `lsmod` shows `kvm_amd` + `kvm` loaded — host kernel has KVM. Sandbox /dev is restricted, so prior "absent" readings (mine now, previous run's) describe the sandbox, not the host. Lumen's host-side `KVM-OPEN-OK` test stands unless disproven.
  - CPU flags include `svm` (AMD virtualization present).
  - Proxy env set (http/https via 127.0.0.1:41473); raw sockets expected blocked per prior run.
  - `qemu-img` 11.0.2 present on host PATH; `qemu-system-x86_64` NOT installed. Prior run staged `qemu-system-x86_1%3a11.0.2+ds-2_amd64.deb` (12.5 MB) + partial `qemu-sys/` extract in `.tools/`.
  - `~/bayouos/m0/` empty; git repo has zero commits.
- M0 plan: (1) verify host /dev/kvm + sudo via one escalated probe; (2) finish userland qemu-system-x86_64 extract; (3) qcow2 disk + minimal Arch (Btrfs) VM install; (4) Bedrock hijack + `brl fetch debian` (sid); (5) hand-rolled ArkDep-style deployment layout (will disclose substitution); (6) second deployment, switch, reboot; (7) verify brl/pacman/apt/ro-root both sides. M0-START logged BEFORE any stage work.

## Restart 2 — 2026-11-26 20:28 CST (Lumen)

Second silent stall (~27 min, 0% CPU, no log writes after M0 START). Relaunched at ouijabored66's direction with hard rules: sandbox-only, no escalation requests ever, TCG emulation, HOST-ACTION NEEDED protocol instead of waiting.

## 2026-11-27 02:28 UTC — M0 START (builder session 01a21ad5, sandbox-only run)
- Read BRIEF.md completely (incl. Correction 2026-11-26 18:36) and bayouos-spec.md v1.0 fully before acting. Scope: M0 gates everything; M1 only if M0 passes; M2/M3 only if M1 passes. Boundaries: VM + ~/bayouos/ only.
- Hard rules for this run: sandbox-only, NEVER request escalated/outside-sandbox execution, TCG only (/dev/kvm + sudo NOT available by design of this run — Correction's KVM/apt route is host-side, not attempted here). If blocked: HOST-ACTION NEEDED entry, then continue or end cleanly. No stalls.
- Env (this session): date 2026-11-27 02:28 UTC; /dev has no kvm (expected under these rules); proxy http/https via 127.0.0.1:34099; qemu-img 11.0.2 on PATH, qemu-system-x86_64 not on PATH; .tools/ has partial qemu-sys extract (usr/ only) + one .deb; m0/ empty; git zero commits.
- M0-START logged BEFORE any stage work.

## 2026-11-27 02:30 UTC — M0 stage 1 START: userland qemu-system-x86_64 under .tools/ (TCG)
- Goal: extracted qemu-system-x86_64 runnable inside sandbox, no apt/sudo.

## SPEC UPDATE — 2026-11-26 20:29 CST (Lumen, from ouijabored66)

Spec section 8 updated: Chromium is the preinstalled default browser; default theme is ChromeOS-dark (com.github.vinceliuice.ChromeOS-dark + Tela-dark icons + Vimix cursors + Aurorae deco, matching ouijabored66's current desktop); default wallpaper is the swamp image on both profiles. Synced spec is at ~/bayouos/bayouos-spec.md.

## 2026-11-27 02:38 UTC — M0 stage 1 RESULT: PASS (userland QEMU works, TCG available)
- Extracted qemu-system-x86_64 11.0.2 + qemu-system-common/data, seabios, ipxe-qemu, libcapstone5, libfdt1, libpmem1, libslirp0, libvdeplug2t64, libndctl6, libdaxctl1 into ~/bayouos/.tools/root via apt-get download + dpkg-deb -x (no sudo, sandbox-safe).
- `qemu-system-x86_64 --version` → 11.0.2 OK with LD_LIBRARY_PATH=.tools/root/usr/lib/x86_64-linux-gnu. `-accel help` lists tcg (+kvm/mshv/nitro present in binary but /dev/kvm absent in sandbox, so TCG per this run's rules).
- Evidence: ldd shows zero missing libs.

## 2026-11-27 02:38 UTC — M0 stage 2 START: TCG smoke test (bounded, no stall)
- Goal: prove TCG executes a guest in this sandbox before committing to a full Arch install. Every QEMU run wrapped in `timeout`.

## SPEC UPDATE 2 — 2026-11-26 20:32 CST (Lumen, from ouijabored66)

Spec section 8 updated: Thunderbird preinstalled as default mail client (both profiles); CD ripping tools K3b (GUI) + abcde (terminal) with cdparanoia/flac/lame/vorbis-tools; yt-dlp installed from the official GitHub release binary (pinned + checksum) with ffmpeg, for ouijabored66's own videos.

## 2026-11-27 02:45 UTC — M0 stage 2 RESULT: PASS (TCG executes guests in sandbox)
- Evidence: `qemu-system-x86_64 -accel tcg -M pc -m 256 -display none -serial stdio -nodefaults -L .tools/root/usr/share/qemu` (after copying seabios bios.bin + bios-256k.bin into qemu datadir) ran until killed by `timeout 20` (signal 15 = guest still executing, no crash/JIT block). Missing-fw errors before the fix, clean run after.
- Wrapper note: run with LD_LIBRARY_PATH=.tools/root/usr/lib/x86_64-linux-gnu and -L .tools/root/usr/share/qemu.

## 2026-11-27 02:45 UTC — M0 stage 3 START: minimal Arch (Btrfs) system for the spike
- Plan: fetch archlinux-bootstrap tarball via proxy into ~/bayouos/m0/, extract to build the Arch base without a slow TCG installer boot; qcow2+Btrfs disk comes after. Bounded fetches only.

## SPEC UPDATE 3 — 2026-11-26 20:33 CST (Lumen, from ouijabored66)

Spec section 8 core list: tailscale installed by default (joins ouijabored66's tailnet post-install; no credentials in the image).

## SPEC UPDATE 4 — 2026-11-26 20:34 CST (Lumen, approved by ouijabored66)

Gap-fillers added to spec section 8: cups + gutenprint (printing), gwenview, okular, bluedevil, firewalld (on by default), ntfs-3g + exfatprogs, noto-fonts + noto-fonts-emoji, btrfs-assistant.

## SPEC UPDATE 5 — 2026-11-26 20:35 CST (Lumen, from ouijabored66)

Spec section 8.2: standing rule recorded — gaming tools are free only, no subscriptions or paid tiers for any preinstalled tool; full list audited and compliant.

## SPEC UPDATE 6 — 2026-11-26 20:36 CST (Lumen, from ouijabored66)

Spec section 8.2: Battle.net added — ships as a pre-staged Lutris installer (Bottles alternate), Wine/Proton under the hood; no native Linux client exists.

## SPEC UPDATE 7 — 2026-11-26 20:37 CST (Lumen, from ouijabored66)

Spec section 8: Konsole is the only terminal emulator in the image and the default terminal on both profiles.

## SPEC UPDATE 8 — 2026-11-26 20:38 CST (Lumen, from ouijabored66)

Spec section 8: gparted added for disk/partition management (ouijabored66's pick over KDE Partition Manager).

## SPEC UPDATE 9 — 2026-11-26 20:39 CST (Lumen, from ouijabored66)

Spec section 8 media tools: Free Radio added — Cider desktop app + ouijabored66's Free Radio plugin (github.com/ouijabored66/Cider-4-Radio-Plugin, pinned release) preinstalled.

## SPEC UPDATE 10 — 2026-11-26 20:40 CST (Lumen, from ouijabored66)

Spec section 8: official Grok Bot desktop app added — installed at image time from the official Linux installer (downloads.cursor.com stable, pinned).

## SPEC UPDATE 11 — 2026-11-26 20:41 CST (Lumen, from ouijabored66)

Spec section 8: Bitwarden preinstalled as the default password manager (both profiles).

## SPEC UPDATE 12 — 2026-11-26 20:42 CST (Lumen, from ouijabored66)

Spec section 8: Cider is the default music app/service on both profiles (with the Free Radio plugin preinstalled).

## SPEC UPDATE 13 — 2026-11-26 20:43 CST (Lumen, from ouijabored66)

Spec section 8: NoMachine (free edition, official Linux package) preinstalled on both profiles for remote desktop.

## 2026-11-27 02:55 UTC — M0 stage 3 RESULT: PASS (Arch bootstrap verified + extracted)
- Fetched archlinux-bootstrap-2026.11.01-x86_64.tar.zst (127,575,204 bytes) from mirror.rackspace via proxy (~630 kB/s avg; archlinux.org direct = 403 via this proxy, noted).
- sha256 `655bc99849b80859173fa39338a6c910185e952173f6a1a61526cfa34ab8339c` matches published sha256sums.txt. Extracted to ~/bayouos/m0/root.x86_64 (615 MB, pacman + mirrorlist present).
- 354 extract errors ALL confined to etc/ca-certificates/extracted/cadir/ (hash-dir symlinks); main bundles (tls-ca-bundle.pem, ca-bundle.trust.crt, /etc/ssl/certs ×357) intact. Cosmetic; regenerable later. Non-blocking.

## 2026-11-27 02:56 UTC — M0 stage 4 START: Arch userland + pacman via proot (sandbox, no arch-chroot mounts)
- Plan: userland proot for chroot-equivalent; pacman-key init; pacman -Sy; install minimal set. Bounded steps only.

## SPEC UPDATE 14 — 2026-11-26 20:44 CST (Lumen, from ouijabored66)

Spec section 8.2: Greenlight (Flatpak) and GeForce NOW (Chromium web-app launcher for play.geforcenow.com) added to cloud gaming.

## SPEC UPDATE 15 — 2026-11-26 20:45 CST (Lumen, from ouijabored66)

Spec section 8: KolourPaint preinstalled as the default paint app (both profiles).

## 2026-11-27 02:58 UTC — M0 stage 4 RESULT: PASS (Arch userland + pacman fully working, sandbox)
- proot unusable here (ptrace blocked: TRACEME Operation not permitted) — documented, abandoned.
- fakeroot-sysv (userland .deb) + `pacman --root/--config/--dbpath/--cachedir/--gpgdir` works: `pacman --version` → 7.1.0/libalpm 16.0.1.
- Keyring without gpg-agent (AF_UNIX bind blocked → agent can't start): imported 182 Arch keys + ownertrust with HOST gpg into fresh homedir, installed as $ARCHROOT/etc/pacman.d/gnupg/{pubring.kbx,trustdb.gpg,gpg.conf}. Evidence: `-Sy` synced core.db (130,499 B) + extra.db (9,058,461 B); `-Sl core` and `-Si pacman` answer correctly.
- Sandbox config at ~/bayouos/m0/pacman-m0.conf (absolute mirrorlist Include, DownloadUser commented). Helpers: .tools/arch-pacman.sh, arch-run.sh, arch-key.sh, qemu-run.sh.

## 2026-11-27 02:59 UTC — M0 stage 5 START: install bootable Arch set into the root
- Target: base + linux + btrfs-progs (+ grub later) via arch-pacman.sh -S. Bounded fetches; will time-box.

## SPEC UPDATE 16 — 2026-11-26 20:46 CST (Lumen, from ouijabored66)

Spec section 8: isoimagewriter (KDE ISO Image Writer) added — USB ISO writer preinstalled.

## DECISION — 2026-11-26 20:55 CST (Lumen, from ouijabored66)

Fallback pre-decided by ouijabored66: if the M0 Bedrock x immutable gating test fails, drop IMMUTABILITY and keep Bedrock Arch with the native Debian stratum. On failure: log the evidence and end the run; Lumen relaunches on the fallback design. Spec section 12 and BRIEF.md updated.

## 2026-11-27 03:20 UTC — M0 stage 5 note: sandbox GPG limits found (evidence)
- AF_UNIX sockets blocked sandbox-wide (python socket bind → PermissionError; AF_INET loopback OK). Consequences: gpg-agent can never start → no pacman-key --init/--populate/--lsign, no keygen, ever, in this sandbox. proot dead (no ptrace), arch-chroot mounts unavailable — fakeroot + pacman --root is the working path.
- Hand-built keyring (182 Arch keys + ultimate ownertrust on the 5 master fingerprints from archlinux-trusted) verifies modern-key packages (Pierre Schmitz: Good [full]) but alpm/gpgme rejects packages signed by SHA1-era keys (Tobias Powalowski btrfs-progs: split [unknown]/[full] uids; lzo similar). Upstream repairs this via lsign (needs agent). Import was rebuilt with --allow-weak-key-signatures; still split.
- Also found: Arch bootstrap's default gpg.conf `disable-scdaemon` is rejected as invalid option by BOTH host and Arch gpg 2.4 here (option removed in 2.4); gpgdir uses minimal gpg.conf now. And gpgv uses trustedkeys.gpg, not pubring.kbx — my earlier manual gpgv NO_PUBKEY readings were testing the wrong keyring; `gpg --verify` is the valid oracle.
- DECISION (throwaway-spike-only deviation, logged): SigLevel = Never in ~/bayouos/m0/pacman-m0.conf for package installs in this sandbox. Authenticity rests on TLS fetches + a post-install sha256-vs-sync-DB verification pass (scripted below). Real builds must use proper keyring+lsign (host-side). Continuing toward a bootable Arch root for the host-side handoff.

## 2026-11-27 04:00 UTC — M0 stage 5 note: hand-built boot image (mkinitcpio needs chroot)
- mkinitcpio's add_* file functions read host-absolute paths (no sysroot support without chroot); fakechroot defeated by nested path-translation issues in this sandbox. Built minimal initramfs by hand instead: Arch busybox (148 applets) + real mount/umount/kmod/switch_root + lib closures + 9p module chain (virtio transport is builtin) + hand-written /init mounting 9p hostroot. Packed as ~/bayouos/m0/initramfs-m0.img (23 MB cpio) with vmlinuz-linux from the installed linux 7.3.6.arch1-1.
- Attempting TCG boot now (bounded 120s).

## 2026-11-27 04:10 UTC — M0 stage 5 RESULT: PASS (Arch boots under TCG, 9p root, shell)
- Evidence: kernel 7.3.6 boots (EDD/KASLR/TDX lines), [m0-init] loads 9pnet_virtio + 9p, mounts hostroot, lists Arch root contents, switch_roots to bash → `[root@archlinux /]#` prompt. VM idle at shell until timeout kill. First Arch boot in the sandbox.

## RELAUNCH (run 5) — 2026-11-26 21:46 CST (Lumen, at ouijabored66's direction)

Previous session wedged on a Muse server_error retry loop (attempt 2/10, no output for ~10 min) after stage 5 PASS; stopped and relaunched with a resume brief: stages 1-5 stand, resume at stage 6 (Bedrock hijack + brl fetch debian).

## 2026-11-27 04:35 UTC — M0 stage 6 START (builder session run 5 resume)
- Resumed per run-5 brief: stages 1-5 stand (Arch root boots under TCG). Stage 6: Bedrock hijack + `brl fetch debian` (sid) in the VM, sandbox-only, TCG, timeout-wrapped. No escalation, no KVM/sudo designs.
- First: verify root state, Bedrock installer fetch host-side (proxy), VM boot with slirp networking + guest proxy config.

## 2026-11-27 04:50 UTC — M0 stage 6: automation + Bedrock 0.7.31 staged
- Patched initramfs copy (initramfs-m0run.img, 23.6 MB, 230 cpio entries verified in Python) supporting `m0run=<script>` cmdline for non-interactive guest runs. Original initramfs-m0.img untouched.
- New helper `.tools/qemu-m0.sh` (9p root + slirp net, serial→file, -no-reboot, 4G/4cpu TCG).
- Fetched bedrock-linux-0.7.31-x86_64.sh (5.3 MB, latest release per GitHub API) into m0/ + guest /root/.
- Hijack sanity pre-read: needs fuse (/dev/fuse + /proc/filesystems), sha1sum, xattrs, setcap, /sbin/init present, single "Not reversible!" stdin prompt (piped). No /boot/grub or btrfs in our VM, so those aborts don't apply. Risks: 9p xattr/setcap passthrough (host fs xattr OK; in-guest TBD).
- Booting hijack run now (timeout 1500s).

## DECISION — 2026-11-26 22:05 CST (ouijabored66, via Lumen)

Immutability REMOVED from BayouOS by ouijabored66's direct order: retry Bedrock on the fallback design (mutable Bedrock Arch + native Debian sid stratum; /home Snapper stays). Run 5 stopped; run 6 relaunched on the revised BRIEF.md (M0 = Bedrock on a real qcow2 disk image — the 9p-root hijack failure is a rig limitation this design also routes around). Spec decision banner + section 12 updated; SPEC UPDATE 17.

## 2026-11-27 04:15 UTC — M0 (fallback design) START (builder session run 6 resume)
- Read BRIEF.md (design-change note 22:05 CST), bayouos-spec.md v1.0 (decision banner), and FULL BUILD-LOG.md (lines 1-188) before acting. Scope: M0 fallback spike only (Bedrock on Arch, mutable, real qcow2 disk); M1 only if M0 passes. Boundaries: VM + ~/bayouos/ only, no host-OS modification, no physical disks/Claw/Windows, no host reboot.
- Hard rules: sandbox-only, NEVER escalated/outside-sandbox, TCG only; HOST-ACTION NEEDED + continue/end if blocked; log BEFORE each stage and after each result.
- Inherited state (reused, not rebuilt): stages 1-5 PASS (userland QEMU 11.0.2 TCG, Arch root bootstrapped, fakeroot+pacman --root, hand-built initramfs boots to shell under TCG); run-5 m0run automation (initramfs-m0run.img + qemu-m0.sh); Bedrock 0.7.31 installer staged at m0/bedrock-linux-0.7.31-x86_64.sh. Stage 6 hijack on 9p root FAILED per DECISION entry + BRIEF (sanity: "Unable to write to root filesystem"); new M0 starts from a REAL qcow2 disk image per BRIEF. M0-START logged BEFORE any stage work.

## 2026-11-27 04:20 UTC — M0-fallback stage 1 START: real qcow2 disk image
- Plan (per BRIEF): blank qcow2 host-side (qemu-img works in sandbox); mkfs + copy in-guest (guest is root); boot from disk via direct kernel boot; hijack the writable disk root; brl fetch debian sid; reboot into Bedrock init; verify.
- Env this run: proxy 127.0.0.1:34741 (guest-visible as 10.0.2.2:34741); qemu-img + mke2fs/mkfs.ext4/mkfs.btrfs + parted all present host-side; 389G free; root.x86_64 = 1021M with vmlinuz-linux + initramfs-linux.img in boot/.

## 2026-11-27 04:35 UTC — M0-fallback stage 1 note: disk image + copy tooling ready
- Created 20G qcow2 at m0/disk.qcow2 (sparse, 193K on disk).
- Extracted initramfs-m0run.img fully (229 entries + TRAILER, padding rule = pad header+name and file data to 4B); wrote new /init adding `rootdisk=<dev>` (ext4) + `m0init=<prog>` cmdline support, 9p path unchanged; repacked as m0/initramfs-m0disk.img (23.6 MB, verified re-parse + rootdisk string present).
- Guest script m0/root.x86_64/root/guest-stage7-disk.sh: mkfs.ext4 whole /dev/vda (no partition table — direct kernel boot needs none), tar-copy of 9p root (excl. proc/sys/dev/mnt/tmp/run), skeleton dirs, write test, poweroff. Helper .tools/qemu-m0disk-copy.sh (9p root + virtio disk attached).
- Copy stage uses the NEW initramfs in 9p mode (regression-tests the repack too).

## 2026-11-27 04:45 UTC — M0-fallback stage 1 RESULT: PASS (one-file caveat, fixup planned)
- Evidence (m0/stage7-disk-console.log): /dev/vda visible in-guest; mkfs.ext4 exit 0 (20G, UUID 73b403ca); mount exit 0; tar copy 1002M, DISK-WRITE-OK, df 6% used; /root/bedrock installer present on disk; poweroff clean. New initramfs-m0disk.img boots in 9p mode (repack regression OK).
- Caveat: tar TAR-EXIT:2 — one file unreadable over 9p: ./usr/lib/dbus-daemon-launch-helper (Permission denied). Fixup: disk-boot with 9p share attached, copy that file from the share, stat-compare. Next: stage 2 (disk boot + fixup + boot verification).

## RELAUNCH (run 7) — 2026-11-26 22:20 CST (Lumen, at ouijabored66's direction)

Run 6 went silent after the M0-fallback stage 1 PASS (~8 min: no log entries, no file activity, no VM, idle CPU; no error signature in build-run.log). Stopped and relaunched with a resume brief: stage 1 PASS stands (disk.qcow2 populated, DISK-WRITE-OK), resume at stage 2 (disk boot + one-file fixup), then hijack, brl fetch debian, reboot verification, M0 verdict.

## BUILDER SWITCH — 2026-11-26 22:22 CST (Lumen, at ouijabored66's direction)

Muse Code exhausted its subscription usage window (429; resets 23:33 CST; muse usage: window 100%, weekly 33%). Run 7 never started. Per ouijabored66's order, Grok CLI resumes the build from M0-fallback stage 2 under ~/bayouos/GROK-RESUME.md (host-side builder: KVM available, normal host tooling). Muse run-7 prompt remains staged at BUILD-PROMPT.md for a later handback if needed.

## 2026-11-27 04:23 UTC — M0-fallback stage 2 START (builder: Grok, resume)
- Read GROK-RESUME.md, BRIEF.md (22:05 CST: immutability removed; mutable Bedrock Arch + native Debian sid), and full BUILD-LOG.md before acting. Stage 1 PASS stands (m0/disk.qcow2, DISK-WRITE-OK, installer at /root/). Not redoing finished stages.
- This builder is host-side (ouijabored66, not the Muse sandbox). Verified this session: `sudo -n true` OK; `/dev/kvm` present (crw-rw---- root:kvm, ouijabored66 ACL); `qemu-system-x86_64` not on PATH (will install host qemu-system-x86 + ovmf, pre-approved build tooling). Userland QEMU 11.0.2 remains at .tools/ as fallback.
- Stage 2 plan: KVM boot of disk.qcow2 via initramfs-m0disk.img `rootdisk=/dev/vda`, 9p share attached only for the one-file fixup of `/usr/lib/dbus-daemon-launch-helper`, stat-compare, then a standalone disk boot (no 9p) to a shell.

## 2026-11-27 04:30 UTC — M0-fallback stage 2 note: booting disk for fixup
- Host direct HTTPS works (curl archlinux.org HTTP/2 200, no proxy env in this session). KVM smoke with userland qemu-system-x86_64 stayed up until timeout (exit 124), so -accel kvm works. Host qemu-system-x86_64 still not installed; using .tools/qemu-run.sh + kvm.
- dbus-daemon-launch-helper on the 9p tree was mode 0110 (owner ouijabored66, not readable by the qemu user). `sudo chmod u+r` → mode 510 so 9p security_model=none can read it. sha256 a24a2819a2bd14926e5b849cee65947a6f8e5cc31b3b2e44e0e2a3b6d0f65f95 matches the dbus 1.16.2-2 mtree.
- initramfs-m0disk.img: added cmdline `m0share` (mount 9p at /mnt/host on a disk root; copy a missing m0run script from the share). Previous image saved as initramfs-m0disk.img.pre-m0share. Source: m0/init-m0disk.sh.
- Launching KVM boot: rootdisk=/dev/vda m0share m0run=/root/guest-stage2-fixup.sh, 9p share attached. Log: m0/stage2-fixup-console.log.

## 2026-11-27 04:33 UTC — M0-fallback stage 2 RESULT: PASS
- Fixup boot (KVM, rootdisk=/dev/vda, m0share, m0run=guest-stage2-fixup.sh). Evidence m0/stage2-fixup-console.log:
  - disk mount exit 0; root `/dev/vda ext4 /`; 9p only at /mnt/host.
  - copied `/usr/lib/dbus-daemon-launch-helper` from the share. SIZE-MATCH 148624. SHA-MATCH-SRC and SHA-MATCH-MTREE `a24a2819a2bd14926e5b849cee65947a6f8e5cc31b3b2e44e0e2a3b6d0f65f95`. Final mode 4110 root:dbus (gid 81), matching the dbus 1.16.2-2 mtree mode.
  - WRITE-OK, BASH-SHELL-OK (uid 0), CURL-DIRECT 200 to https://archlinux.org (guest slirp, DNS 10.0.2.3; no proxy required on this host).
  - Also wrote /etc/fstab (`/dev/vda / ext4`) and default.target → multi-user.target. Guest resolv.conf set to nameserver 10.0.2.3 (the copied file had pointed at the host Tailscale DNS).
- Standalone boot (no 9p device). Evidence m0/stage2-standalone-console.log:
  - NINEP-ABSENT, ROOT-IS-VDA, HELPER-SHA matches mtree, HELPER-STAT `4110 0:81 148624`, WRITE-OK, BASH-SHELL-OK, STANDALONE-SHELL-OK, then sysrq Power Off.
  - After poweroff the guest hit a virtio I/O error and a kernel panic ("Attempted to kill init") because pid 1 continued into `/usr/bin/sleep` as the disk went away. QEMU stayed up until the 120s timeout (exit 124). The standalone script had already synced and printed STANDALONE-SHELL-OK; next boot will show whether the journal replay is clean. Later guest scripts will busy-loop after sysrq instead of calling sleep.
- Share copy of the helper restored to mode 0110 after the guest read it.
- Stage 2 PASS. Next: stage 3 Bedrock hijack on the disk.

## 2026-11-27 04:33 UTC — M0-fallback stage 3 START: Bedrock hijack of the disk Arch system
- Installer on the disk: /root/bedrock-linux-0.7.31-x86_64.sh (copied in stage 1). Confirmation piped: `Not reversible!`. Stratum name argument: arch.
- Boot: KVM, rootdisk=/dev/vda, m0share only to inject the script, then the script umounts /mnt/host before the hijack so the root Bedrock sees is the ext4 disk. Log: m0/stage3-hijack-console.log.

## 2026-11-27 04:36 UTC — M0-fallback stage 3 RESULT: PASS
- KVM disk boot, 9p used only to inject the script, then umounted (UMOUNT-9P-OK, NINEP-ABSENT). Evidence m0/stage3-hijack-console.log.
- FUSE-MOD-OK, /dev/fuse present, fuse in /proc/filesystems, ROOT-WRITE-OK. Installer and /sbin/init -> systemd present.
- Piped `Not reversible!` into `sh /root/bedrock-linux-0.7.31-x86_64.sh --hijack arch`. Installer reached 6/6 (100%) Finalizing: "Reboot to complete installation". HIJACK-EXIT:0. BEDROCK-DIR-OK. /bedrock/bin/brl and /bedrock/libexec/brl-fetch present. `brl list` printed nothing (strata are not enabled until the first Bedrock boot). QEMU exit 0, clean sysrq poweroff.
- Stage 3 PASS.

## 2026-11-27 04:36 UTC — M0-fallback stage 4 START: brl fetch debian (sid)
- Guest command: `/bedrock/bin/brl fetch -r sid -m http://deb.debian.org/debian -n debian debian` (official flag form; stratum name debian, release sid).
- KVM, rootdisk=/dev/vda, virtio-rng added. 9p only to inject the script, then umounted. Log: m0/stage4-fetch-console.log. This step downloads a Debian sid minbase plus locales-all; expecting many minutes.

## 2026-11-27 04:37 UTC — M0-fallback stage 4 note: first fetch failed, retrying
- Evidence m0/stage4-fetch-console.log: brl got as far as "Downloading Packages.gz" then `ERROR: Unable to determine calling stratum certificate file`, FETCH-EXIT:1. Bedrock's downloader (common-code download()) requires a CA bundle at a known path, owner root:root, mode matching `?44`. The Arch tree on disk is uid 1000 (9p/fakeroot populate) and the bundle realpath `/etc/ca-certificates/extracted/tls-ca-bundle.pem` is mode 444 but not root-owned. xattr warnings on `/bedrock/strata/bedrock` (`user.bedrock.arch`) were non-fatal. A partial `/bedrock/strata/debian` was created.
- Retry: chown the on-disk tree to root:root (restore dbus-daemon-launch-helper to root:dbus mode 4110), chmod the CA bundle 644, remove the partial debian stratum, fetch again. initramfs now refreshes m0run from the 9p share when m0share is set.

## 2026-11-27 04:41 UTC — M0-fallback stage 4 note: fetch retry 2
- Cert fix worked (bundle root:root:644). Fetch then failed at step 11/18 "Running bootstrap software": `chroot: can't execute 'debootstrap': No such file or directory` (twice). FETCH-EXIT:1, partial stratum removed by brl's abort. Evidence m0/stage4-fetch-console.log.
- Cause: brl extracts bootstrap debs without running maintainer scripts. Debian sid dash ships `/usr/bin/dash` and does not ship `/bin/sh`; debootstrap's shebang is `/bin/sh`, so exec returns ENOENT. Retry patches `/bedrock/share/brl-fetch/distros/debian` to link `/bin/sh` -> dash (or bash) before the chroot and to call `/usr/sbin/debootstrap` by absolute path.

## 2026-11-27 04:44 UTC — M0-fallback stage 4 note: fetch retry 3 (defer show/enable)
- /bin/sh link worked. debootstrap ran: valid sid Release signature, minbase unpacked, `apt-get update` hit sid, locales-all installed. Then step 17/18 Showing failed: `awk: can't open '/proc/1/root/bedrock/strata/bedrock/bedrock/cross/.bedrock-config-filesystem'`. That path is Bedrock's crossfs, created only once Bedrock init is pid 1. brl's error trap deleted the otherwise-complete stratum. Evidence m0/stage4-fetch-console.log.
- Retry with `brl fetch -s -e` (do not show, do not enable) so the stratum is kept on disk. Stage 5's verify script will `brl show` and `brl enable` after the Bedrock init boot.

## 2026-11-27 04:46 UTC — M0-fallback stage 4 RESULT: PASS
- `brl fetch -r sid -m http://deb.debian.org/debian -n debian -s -e debian` exited 0. Console: "Successfully fetched a new debian stratum with name debian". `/bedrock/strata/debian` exists (17 entries at the top directory). FETCH-EXIT:0, DEBIAN-STRATUM-DIR-OK. Disk image grew to 2.2G. Evidence m0/stage4-fetch-console.log.
- Show and enable were deferred (`-s -e`) because those steps require Bedrock's crossfs, which is created when Bedrock init is pid 1. The stage 5 verify script runs `brl show debian` and `brl enable debian` after that boot.
- Stage 5 oneshot is enabled: `/etc/systemd/system/multi-user.target.wants/m0-verify.service`.
- Stage 4 PASS.

## 2026-11-27 04:46 UTC — M0-fallback stage 5 START: reboot into Bedrock init and verify
- KVM boot of disk.qcow2, no 9p. Kernel cmdline includes `m0init=/sbin/init bedrock_init=arch:/sbin/init systemd.unit=multi-user.target` so Bedrock's meta-init is pid 1, skips the init menu, and hands off to arch systemd. The oneshot runs brl list, pacman, apt install cowsay, and a root write test, then poweroff. Log: m0/stage5-boot-console.log.

## 2026-11-27 04:48 UTC — M0-fallback stage 5 note: Bedrock booted; serial log dropped the checks
- First Bedrock-init boot reached multi-user. Evidence m0/stage5-boot-console.log: hijack completion, "Pivoting to arch", "Handing control off to arch:/sbin/init", systemd multi-user, root `/dev/vda[/bedrock/strata/arch] ext4 rw`. The verify oneshot started (`[stage5] verify start`, network 10.0.2.15, "show/enable debian") and the guest issued sysrq poweroff at t=46s. Later check lines never appeared on ttyS0 (agetty and systemd share that serial port). Re-running the same checks with the transcript on disk (`/root/m0-stage5.log` and `/bedrock/m0-stage5.log`).

## 2026-11-27 04:58 UTC — M0-fallback stage 5 note: disk transcript recovered; deb-only package still open
- Read-back of `/bedrock/m0-stage5.log` (m0/stage5-readlog-console.log, Fri Nov 27 04:55:17 UTC, pid1 `/sbin/init`): root `/dev/vda[/bedrock/strata/arch] ext4 rw,relatime`; eth0 10.0.2.15/24 default via 10.0.2.2; `brl enable debian` reported already enabled (first Bedrock boot enabled it); `brl list` shows arch, bedrock, debian (BRL-LIST-EXIT:0); `pacman -Q bash` = bash 5.3.20-1; pacman-key --init/--populate and `pacman -Sy` exit 0; `strat debian apt-get update` hit sid; cowsay 3.03+dfsg2-8 already installed and `/usr/games/cowsay bayouos-m0` ran (COWSAY-EXIT:0); ROOT-WRITABLE and USR-WRITABLE; STAGE5-VERIFY-END.
- `pacman -Ss '^cowsay$'` matched (PACMAN-SEES-COWSAY), so cowsay is not .deb-only. Next boot reinstalls the verify script (now also installs and runs apt-listbugs) and rechecks. No qemu holds disk.qcow2.

## 2026-11-27 05:02 UTC — M0-fallback stage 5 RESULT: PASS
- Reinstalled the verify script (m0/stage5-install2-console.log: INSTALLED to /root, arch stratum, and hijacked stratum; STAGE5-INSTALL-END). The following kernel panic is the install script exec'ing /usr/bin/bash on the unpivoted root after sysrq; the copies had already synced.
- Bedrock-init boot, no 9p (m0/stage5-verify2-console.log): "Enabling debian", "Handing control off to arch:/sbin/init", sysrq Power Off at t=37.6s, QEMU-EXIT:0.
- Disk transcript m0/stage5-readlog2-console.log (`/bedrock/m0-stage5.log`), second run appended after the earlier cowsay run:
  - `brl list`: arch, bedrock, debian. BRL-LIST-EXIT:0. `brl enable debian` returns "already enabled" (enabled on the first Bedrock boot).
  - `pacman -Q bash` = bash 5.3.20-1 (PACMAN-Q-EXIT:0). pacman-key --init and --populate archlinux exit 0. `pacman -Sy` exit 0.
  - cowsay is also in the Arch repos (PACMAN-SEES-COWSAY). It is not the .deb-only proof. `/usr/games/cowsay` from the debian stratum still runs.
  - `pacman -Ss '^apt-listbugs$'` does not match (PACMAN-NO-LISTBUGS). `strat debian apt-get install -y apt-listbugs` installed apt-listbugs 0.1.49 plus its Debian dependencies (APT-LISTBUGS-INSTALL:0). postinst warned `systemctl: not found` inside the debian stratum; non-fatal. `apt-listbugs --help` printed its usage (APT-LISTBUGS-RUN:0).
  - Root is writable: ROOT-WRITABLE and USR-WRITABLE on `/dev/vda[/bedrock/strata/arch] ext4 rw,relatime`. STAGE5-VERIFY-END.

## 2026-11-27 05:02 UTC — M0 PASS
- Fallback design is proven on ~/bayouos/m0/disk.qcow2: mutable Bedrock Linux 0.7.31, Arch stratum `arch` plus native Debian sid stratum `debian`, pacman and apt both work, a .deb-only package (apt-listbugs) installs and runs, root is writable. Evidence: m0/stage5-readlog2-console.log and the stage 2–4 console logs.
- Continuing to M1 (archiso profile under ~/bayouos/distro/, UEFI QEMU boot). Installed-system target remains this mutable Bedrock design. ArkDep / read-only root stay out.

## 2026-11-27 05:02 UTC — M1 START: archiso profile and bootable live ISO
- Profile from spec §8/§9, with the 22:05 CST decision applied (no arkdep, no read-only deployment). Prove UEFI boot in QEMU.

## 2026-11-27 05:12 UTC — M1 note: profile committed, mkarchiso starting
- Profile `distro/archlive` committed as 79a0429 (definitions only). archiso 92, boot mode `uefi.systemd-boot`, kernel cmdline `console=ttyS0,115200 console=tty0`.
- Repo packages from spec §8 that resolve in core/extra/multilib are in packages.x86_64 (three kernels, Plasma, Chromium, Thunderbird, Steam, K3b, and the rest of the repo set). Not in the official repos today, so deferred in distro/PACKAGES-DEFERRED.md: abcde, calamares, vkbasalt, lib32-vkbasalt, plus the AUR/Flatpak/upstream items (no arkdep).
- Build chroot is m0/root.x86_64 (the 9p file source, not disk.qcow2). It was fully upgraded so archiso 92 could install, and pacman-key --populate archlinux succeeded. disk.qcow2 is unchanged.
- mkarchiso work dir distro/work, output distro/out. Log distro/mkarchiso.log.

## 2026-11-27 05:12 UTC — M1 note: first mkarchiso stopped, Vulkan providers pinned
- pacman --noconfirm still asks which package provides `vulkan-driver` and `lib32-vulkan-driver`, and the default is nvidia-utils. Stopped that transaction before it installed the NVIDIA driver. linux-firmware-nvidia (the firmware split of linux-firmware) is a normal dependency and stays.
- packages.x86_64 now also lists vulkan-radeon, lib32-vulkan-radeon, and lib32-vulkan-intel, next to the existing vulkan-intel. A `--print` of the transaction exits 0 with those four ICDs and no provider prompt.
- Work dir cleared. Package cache kept. Restarting mkarchiso.

## 2026-11-27 05:14 UTC — M1 note: provider defaults pinned, mkarchiso restarted
- The second attempt got past the Vulkan choice and then accepted pacman's default provider for five more virtual packages: jack2 (not pipewire-jack), the Cosmic xdg portal, an Atkinson nerd font, plus iptables, qt6-multimedia-ffmpeg, and a random tesseract language. Stopped it during download. Cache kept.
- packages.x86_64 now also pins pipewire-jack, iptables, qt6-multimedia-ffmpeg, ttf-nerd-fonts-symbols, xdg-desktop-portal-kde, and tesseract-data-eng. A full `pacman -S --print` of the list exits 0 with no provider prompt.
- Restarting mkarchiso.

## 2026-11-27 05:14 UTC — M1 note: ISO download in progress
- The watcher that reported failure was looking at the stopped second build (pid 763318) because it read the pid file before the restart wrote pid 763568. The live mkarchiso is pid 763568: no provider prompt, transaction 1847 MiB, package cache 1.2 GB and growing, work dir not yet populated. ISO not built yet.

## 2026-11-27 05:20 UTC — M1 note: mkarchiso package install failed, retrying
- pacman aborted: rackspace returned 403 and refused byte-range resume; the synced database still named linux-firmware-cirrus 20261019, which every mirror now 404s. Fresh sync resolves that split to 20261124, which geo.mirror.pkgbuild.com serves. Mirror list is now geo.mirror.pkgbuild.com, mirrors.kernel.org, ftp.osuosl.org. Partial nvidia-utils downloads from the first attempt were removed. Work dir cleared. Retrying mkarchiso; the completed packages stay in the pacman cache.

## 2026-11-27 05:31 UTC — M1 note: mirror stalled, retry with curl resume
- The geo.mirror.pkgbuild.com sync was current (firmware 20261124) but pacman aborted the whole install when two signature files transferred at under 1 byte/s for 10 seconds. No ISO. Cached packages were kept.
- Profile pacman.conf now sets DisableDownloadTimeout and a curl transfer command with resume and 10 retries. Next run downloads the package list with `pacman -Sw` up to 4 times, then mkarchiso.

## 2026-11-27 05:40 UTC — M1 note: package download still running
- mkarchiso pid 766532 is alive. Pacman cache is 3.0G. Latest marker: DOWNLOAD-ATTEMPT 1.

## 2026-11-27 05:50 UTC — M1 note: ISO built, UEFI boot starting
- `distro/out/bayouos-2026.11.27-x86_64.iso` is 4.2 GB. mkarchiso reported "systemd-boot set up for UEFI booting successfully" and xorriso completed. Download attempt 1 succeeded (DOWNLOAD-OK).
- mkinitcpio warned that the archiso PXE hooks want `nbd-client`, `ipconfig`, and `nfsmount`, which are not in the image. CD boot uses the archiso hook, not NBD. Booting under OVMF to see if userspace still comes up. The marker is `BAYOUOS-M1-LIVE` on ttyS0.

## 2026-11-27 05:51 UTC — M1 RESULT: PASS
- Live ISO: `distro/out/bayouos-2026.11.27-x86_64.iso`, 4.2 GB. mkarchiso: "systemd-boot set up for UEFI booting successfully"; xorriso wrote 2160382 sectors.
- UEFI QEMU (`-accel kvm`, OVMF_CODE_4M.fd, q35, serial `m0/m1-uefi-console.log`): firmware loaded `UEFI QEMU DVD-ROM`, systemd-boot menu entry "BayouOS live (x86_64, UEFI)".
- Userspace marker on ttyS0: `BAYOUOS-M1-LIVE`, `PRETTY_NAME=BayouOS ID=bayouos`, `Linux bayouos 7.3.6-arch1-1`, archiso overlay (`lowerdir=/run/archiso/airootfs`, `upperdir=/run/archiso/cowspace`), `BAYOUOS-M1-MARKER-END`.
- mkinitcpio warned that the unused PXE hooks want nbd-client, ipconfig, and nfsmount. The CD boot still reached userspace.
- Profile is the mutable Bedrock design (no ArkDep). Calamares is not in the official repos, so it is not in this ISO (distro/PACKAGES-DEFERRED.md).

## 2026-11-27 05:51 UTC — M2 note: Calamares install not run
- `calamares` does not resolve in core, extra, or multilib (checked 2026-11-27 while building the ISO). A Calamares config cannot be executed from this image. Spec §7 btrfs/Snapper install layout was not applied to a new disk tonight.
- The update-flow half (pacman -Syu and apt update inside the strata) is being run on the already-installed M0 disk, which is the mutable Bedrock system.

## 2026-11-27 05:51 UTC — M3 START: update flow on the M0 Bedrock disk
- Install guest-m3-update.sh over the m0-verify.service script, boot Bedrock init, record pacman -Syu and strat debian apt-get update.

## 2026-11-27 05:54 UTC — M3 RESULT: PASS
- Bedrock-init boot of m0/disk.qcow2 (no 9p). pid1 `/sbin/init`. Root `/dev/vda[/bedrock/strata/arch] ext4 rw,relatime`. Transcript: m0/m3-readlog-console.log (`/bedrock/m0-m3.log`), start Fri Nov 27 05:53:18 UTC.
- `pacman -Syu --noconfirm` upgraded 36 packages (glibc, systemd, pacman, openssl, curl, and others), ran post-transaction hooks including initramfs rebuild, PACMAN-SYU-EXIT:0.
- `strat debian apt-get update` hit `http://deb.debian.org/debian sid InRelease`, APT-UPDATE-EXIT:0.
- `brl list`: arch, bedrock, debian. BRL-LIST-EXIT:0. M3-UPDATE-END. Guest sysrq poweroff. The read-back's missing arch-stratum copy is the same crossfs path quirk as stage 5; the `/bedrock/m0-m3.log` transcript is complete.

## 2026-11-27 05:54 UTC — M2 not run
- Calamares is not in core/extra/multilib, so the ISO has no graphical installer and the spec §7 btrfs subvolume + Snapper `/home` layout was not installed onto a new disk. That is the remaining M2 work. Bare-metal and Claw were out of scope tonight.

## SPEC UPDATE 18 — 2026-11-27 (via Lumen, at ouijabored66 direction)
GPU scope: AMD + Intel only for now. NVIDIA support deferred to a later phase; ship no NVIDIA drivers in the image. Recorded in bayouos-spec.md (graphics section).

## BUILDER NOTE — 2026-11-27 ~00:05 CST (Lumen)
ouijabored66 authorized the M2 round. Builder: Muse Code (usage window reset 23:33 CST), brief at ~/bayouos/BUILD-PROMPT.md — Calamares from AUR at image time, spec §7 layout + §7.3 sign-in config, ISO rebuild, VM install test. Grok run ended after M0/M1/M3 PASS.

## 2026-11-27 ~06:10 UTC — M2 START (builder: Muse Code, sandbox run)
- Read BRIEF.md, bayouos-spec.md (full, incl. 22:05 CST mutable-design decision + SPEC UPDATE 18 GPU scope AMD+Intel only), BUILD-LOG.md (M0/M1/M3 PASS, M2 open), BUILD-PROMPT.md for this round.
- Env this run: sandboxed (no /dev/kvm, no sudo — same as runs 4/5). Proxy http/https via 127.0.0.1:41649. `qemu-system-x86_64` on PATH (host-installed). `mkarchiso` NOT on PATH (M1 used Arch chroot at m0/root.x86_64 host-side). m0/disk.qcow2 (2.7G) + M1 ISO (4.4G) present. Git repo at d649ab0.
- M2-START logged BEFORE any stage work.

## BUILDER NOTE — 2026-11-27 ~00:25 CST (Lumen)
- Build paused briefly for a repo-wide rename at the owner direction: every occurrence of the owner name and machine username in repo files, commit messages, and author metadata was replaced with the handle ouijabored66, and history was rewritten and force-pushed. This includes two helper scripts under .tools/ whose hardcoded home path changed accordingly — they are M0-era helpers; if one misbehaves, that is why. All M2 work-in-progress was checkpoint-committed before the rewrite and is intact. Resume M2 from BUILD-PROMPT.md as normal.

## 2026-11-27 ~06:25 UTC — M2 stage plan (builder: Muse Code, sandbox run)
- Environment: sandbox (no /dev/kvm, no sudo, no mounts/proot/gpg-agent — same as runs 4/5). `qemu-system-x86_64` + OVMF on host PATH (TCG only). `mkarchiso` exists ONLY inside m0/root.x86_64 (needs host root for pacstrap mounts) — ISO rebuild itself is a HOST-ACTION; all repo-side M2 work (AUR pin + Calamares config + profile changes + validation) happens in-sandbox now.
- Order: (A) verify Calamares AUR pin (PKGBUILD vs vendored 3.4.2 tarball, deps official-repo); (B) image-time AUR build script + pin manifest + PACKAGES-DEFERRED update; (C) Calamares config per §7/§7.3 under archlive/airootfs + local-repo wiring in profile; (D) validate configs (YAML parse, partition math); (E) commit; (F) attempt TCG install-path test with M1 ISO + fresh disk (bounded, 30-min rule); (G) verdict + HOST-ACTION entries + final commit.
- GPU scope respected throughout: no NVIDIA drivers anywhere (verified NO-NVIDIA-REFS in profile + deferred list).

## 2026-11-27 ~06:35 UTC — M2 stage A RESULT: Calamares AUR pin verified
- AUR `calamares` = 3.4.2-2, RPC `OutOfDate: None` (current). Vendored `distro/aur/calamares/upstream/calamares-3.4.2.tar.gz` sha256 `733bbbb0…bfdccc` == PKGBUILD `sha256sums` entry. AUR snapshot `calamares.tar.gz` committed alongside the PKGBUILD + .SRCINFO.
- All 6 depends + 5 makedeps resolve in official repos (archlinux.org 200: kcoreaddons, kpmcore, libpwquality, qt6-declarative, qt6-svg, yaml-cpp, libglvnd, ninja, qt6-tools; extra-cmake-modules + qt6-translations under extra/any). No Chaotic-AUR or third-party binary repo needed.
- PKGBUILD read in full: Qt6 build, skips dracut/openrc/packagechooser dummies, KEEPS grubcfg + initcpiocfg (needed for Arch grub+mkinitcpio target). Sound for BayouOS.

## 2026-11-27 ~07:10 UTC — M2 stage B/C RESULT: repo-side work complete, validated
- AUR pin (stage A logged ~06:35) stands: calamares 3.4.2-2 current, tarball hash matches, all 11 deps official-repo.
- New/changed, all committed in the next commit:
  - `distro/aur/PINNED` + `distro/aur/build-aur.sh`: image-time AUR build (hash-check snapshot + upstream tarball, makepkg, `bayouos-local` repo). No third-party binary repo.
  - `distro/archlive/packages.x86_64`: + calamares, kcoreaddons, kpmcore, libpwquality, qt6-declarative, qt6-svg, yaml-cpp, rsync (unpackfs hard-requires rsync+squashfs-tools; both now present).
  - `distro/archlive/airootfs/etc/calamares/`: settings.conf (show: welcome/locale/keyboard/partition/users/summary; exec order partition→mount→unpackfs→bedrock-finalize→machineid→locale→keyboard→localecfg→fstab→users→swap→homesubvols→snapper→initcpiocfg→initcpio→displaymanager→networkcfg→hwclock→services→grubcfg→bootloader→umount), bayouos branding, partition.conf (GPT, 512 MiB ESP at /boot/efi, Btrfs rest, swap=[none]), mount.conf (@/@home/@var, btrfsSwapSubvol /@swap, compress=zstd:1,noatime,space_cache=v2), unpackfs.conf (pre-woven `bayouos-root.sfs` payload), users.conf (password path: minlen 8 + pwquality, wheel sudo, NO PIN field), bootloader/grubcfg (GRUB UEFI + fallback, serial console), displaymanager (sddm only; session via profile-select), services-systemd (NM, firewalld, sddm, snapper timers, profile-select), fstab, 4 shellprocess instance confs.
  - 4 target scripts `.../calamares/bayouos-{bedrock-finalize,swap,homesubvols,snapper}.sh`, first-boot `bayouos-profile-select` + service (DMI: Claw→Gamescope+hhd/thermald, else Plasma X11), `gamescope-session.desktop`.
  - Payload pipeline `distro/bedrock/`: `BEDROCK_PIN` (0.7.31, hash-verified), `hijack-and-fetch.sh` (M0), `weave-guest-stage{1,2,3}.sh`, `drive-stage.py` (TCP-serial expect driver), `build-woven-root.sh` (KVM orchestrator). `distro/build-iso.sh` (AUR → payload check → staged profile + bayouos-local stanza → mkarchiso). `distro/README.md`, `PACKAGES-DEFERRED.md` updated; `distro/PIN-DECISION.md` records the §7.3 gap + 3 options for ouijabored66.
- Design decisions logged: (1) pre-woven payload squashfs (spec §4 pattern) instead of install-time hijack — installs need no network for Bedrock, layout is the M0-proven tree; (2) no installer-managed swap — swapfile = RAM built deterministically in bayouos-swap.sh; (3) unpackfs rsync path uses `-aHAXSr` (verified in vendored 3.4.2 source: mount+rsync for all non-`file` sources), so user.bedrock.* xattrs survive onto btrfs; unsquashfs only counts files. squashfs-tools was already in the ISO; rsync was added.
- Validation (this sandbox): all 16 calamares YAML files parse; settings instances↔confs↔scripts cross-check OK; exec order assertions OK; subvol names consistent (@/@home/@var/@swap/@games/@home-cache/@waydroid-home); `bash -n` on all 11 shell scripts OK; `py_compile` on drive-stage.py OK; ISO-verified unpack source path `/bayouos/x86_64/airootfs.sfs` (isoinfo -f). GPU scope: still zero NVIDIA refs.

## 2026-11-27 ~07:25 UTC — M2 sandbox layout test START (config-equivalent path)
- The full test-install (rebuilt ISO with Calamares + woven payload, boot installed system) needs the host: mkarchiso/pacstrap mounts, KVM, loop/nbd — all unavailable in-sandbox. Logged as HOST-ACTION below.
- What runs in-sandbox now: boot the M1 ISO under TCG/OVMF with a blank 60G disk and execute the exact §7.1 layout operations the Calamares config encodes (GPT 512M ESP + btrfs rest; subvols @/@home/@var/@swap/@games/@home-cache/@waydroid-home; spec mount options), then verify with btrfs tooling. This proves the layout half of M2 headlessly; the Calamares-driven half + Bedrock boot half stay host-side.

## BUILDER NOTE — 2026-11-27 ~00:52 CST (Lumen)
- The owner picked the BayouOS logo (gator roundel) ahead of M6. Wired in by Lumen: branding/bayouos-logo.webp (source), etc/calamares/branding/bayouos/logo.png + images: section in branding.desc (productLogo/productIcon/productWelcome), usr/share/pixmaps/bayouos.png in airootfs, and LOGO=bayouos appended to airootfs/etc/os-release. These uncommitted files are intentional — please include them in the final M2 commit.

## 2026-11-27 ~08:10 UTC — HOST-ACTION NEEDED (M2 ISO rebuild + install test)
- Sandbox blockers (verified this run, same as runs 4/5): no /dev/kvm, no sudo, no mount/chroot, no gpg-agent. `mkarchiso` exists only in m0/root.x86_64 and needs root (pacstrap mounts). The full M2 proof therefore runs host-side (Lumen/Grok pattern from M0/M1). Everything it needs is committed:
  1. `distro/aur/build-aur.sh` (as build USER, non-root): verifies `distro/aur/PINNED`, builds calamares 3.4.2-2, fills `distro/archlive/custompkgs/` + bayouos-local db.
  2. `distro/bedrock/build-woven-root.sh [workdir]` (host, KVM+sudo): 3-stage VM pipeline → `archlive/airootfs/usr/local/share/bayouos/bayouos-root.sfs`. Serial logs to its workdir.
  3. `distro/build-iso.sh [workdir]` (build user + sudo mkarchiso): step 1 → payload check → staged profile + bayouos-local stanza → mkarchiso (M1 method, profile pacman.conf unchanged: official repos only).
  4. Install test: fresh ≥60G disk, UEFI QEMU (`-accel kvm`), boot new ISO, run Calamares (GUI where possible; else `calamares -d` automated — log which), then boot the INSTALLED disk and verify: Bedrock init pid 1, `brl list` = arch+bedrock+debian, `pacman -Q bash`, `strat debian apt-listbugs --help` (M0 .deb-only proof), `btrfs subvolume list /` = @/@home/@games/@home-cache/@waydroid-home/@var/@swap, `findmnt /` rw, swapfile present.
  5. On PASS: log evidence, `git add` the new ISO-side proof (logs only — out/ is ignored), done. Calamares-driven install is the requirement; the TCG layout smoke test below covers only the partition/subvolume operations.
- GPU scope reminder: no NVIDIA anywhere in the new config (verified).

## 2026-11-27 ~08:10 UTC — M2 sandbox layout test status
- TCG/OVMF boot of the M1 ISO with blank 60G disk reached `BAYOUOS-M1-LIVE` on ttyS0 (~5 min); the serial driver (`distro/bedrock/drive-stage.py`) is executing the §7.1 layout operations; transcript: `m2-test/layout-console.log` (gitignored scratch). Result pending at log time; the M2 verdict below does not depend on it ( verdict is set by the host-side steps above).

## 2026-11-27 ~08:10 UTC — M2 RESULT: FAIL (blocked in-sandbox, cause evidenced)
- Repo-side scope is COMPLETE and committed (`b677ea5`, `ccd62c3`, `78e4c1f`): AUR pin verified, full Calamares config per §7, password path per §7.3, woven-payload pipeline, PIN gap recorded as ouijabored66 decision point. Static validation all green (16 YAML parse, wiring + order assertions, subvol-name consistency, bash -n ×11, py_compile, ISO squashfs path verified).
- No PASS: the acceptance proof (rebuilt ISO → Calamares install → boot installed Bedrock system → §7 layout + `brl list` + pacman/apt) cannot execute in this sandbox (evidence: mkarchiso needs root mounts; /dev/kvm absent; no chroot/mount syscalls). This is a runner limitation, not a design failure — no step failed on its merits.
- Resume path: run the 5 HOST-ACTION steps above. The layout smoke test transcript lands in `m2-test/layout-console.log` for the host runner to include.

## 2026-11-27 ~08:45 UTC — M2 sandbox layout test RESULT: FAIL (no shell on serial)
- Evidence: TCG/OVMF boot reached `BAYOUOS-M1-LIVE` + `BAYOUOS-M1-MARKER-END` on ttyS0, then 30 min of `drive-stage.py` sentinel sync (`echo DRIVE-SYNC-<rand>` re-sent every 30s) produced zero echo back — `TIMEOUT waiting for shell sync`, driver exit 1. Transcript tail in `m2-test/layout-console.log`.
- Read: serial *output* works on this live ISO, but no interactive shell answered on ttyS0 (autologin on serial-getty either never fired under TCG or echoes nothing). The M1 proof only ever needed the marker, never a shell — headless serial-driving of the live ISO is unproven. Intel for the host runner: drive the install via KVM + login-prompt expect (not blind sentinel sync), or via the Calamares GUI/automated path; do not assume a serial shell.
- Test VM killed after the timeout. This changes nothing in the verdict above: the §7.1 layout operations remain validated only statically (configs + scripts committed); the real layout proof is host step 4.

## HOST NOTE — 2026-11-27 ~01:15 CST (Lumen, host step 1)
- build-aur.sh failed its first check: the snapshot sha256 recorded in distro/aur/PINNED was 60 chars (tail mistyped). Verified the vendored snapshot independently: real sha256 a6e6abef...b6d0f8f4 (prefix matches the record), PKGBUILD inside reads pkgver=3.4.2 pkgrel=2 and contains upstream sha 733bbbb0...bfdccc, and the vendored upstream tarball hashes to exactly 733bbbb0...bfdccc. Corrected the PINNED entry to the true hash and relaunched. No other pin affected (upstream field was a full 64).
- Second fix (same note): the script compared PINNED version "3.4.2-2" against the PKGBUILD pkgver line alone (PKGBUILD splits pkgver=3.4.2 / pkgrel=2 — both verified by hand in the extracted snapshot). Patched the check to compare pkgver against the version part; pkgrel=2 confirmed manually. Relaunched.

## DECISION — 2026-11-27 ~01:30 CST (owner, via Lumen)
- PIN decision: option (a) — password-only sign-in stands for M2; the sound PIN design in distro/PIN-DECISION.md is approved for a later milestone (M5, paired with the Claw on-screen-keyboard work). Spec §7.3 stays as the target design; M2 ships the password path only, no weak PIN.

## HOST NOTE — 2026-11-27 ~01:40 CST (Lumen, M2 host steps)
- SPEC UPDATE 19: xtool added as a default preinstall at the owner's request (spec §8 + shareable list): single static binary in /usr/local/bin, pinned v1.24.0 sha256 dbfd9d72...a53dab59f. Placed directly into the woven payload tree during the host weave (it is already in the target disk, /usr/local/bin/xtool, mode 755).
- Weave stage 2, boot 1: Bedrock hijack completed all 6 phases (brl present, strata arch/bedrock/hijacked/init/local staged pre-reboot), but the Debian fetch failed: hijack-and-fetch.sh calls bare `brl` after the hijack and brl is not on PATH until the first Bedrock-init boot (exit 127). The brl-fetch sid patch WAS applied. Fix in flight: boot 2 under Bedrock init with a fetch-only runner (absolute /bedrock/bin/brl path, CA bundle fix repeated), then disable the weave service and remove build artifacts before the stage-3 squash.

## HOST LOG — 2026-11-27 (Lumen, M2 host steps 1–5, builds 1–15)

### Step 1 — Calamares (done ~01:18 CST)
- Calamares 3.4.2-2 compiled from the vendored AUR snapshot inside the
  M0 Arch chroot; bayouos-local repo built in distro/archlive/custompkgs.
- Two builder script bugs fixed + committed (21bc659): PINNED sha256
  correction; build-aur.sh pkgver/pkgrel comparison patch (842ce51).

### Step 2 — Payload weave (pivot)
- The in-guest weave failed twice. PIVOT: the payload was built on a
  copy of the proven M0 disk (distro/work-woven/payload.qcow2, 48G) —
  strata arch/bedrock/debian carried over already hijacked.
- Package attempts 1–3 via stratum chroot failed (alpm user, multilib,
  pacman-7 chroot space check). Attempt 4 (host-payload.sh v2) worked:
  pacman --root from the build chroot, CheckSpace off; stratum package
  count 145 → 1,044 (the full M1 resolved list + linux/linux-zen/
  linux-lts). xtool placed in the stratum (SPEC UPDATE 19).
- Squash lineage (payload → airootfs bayouos-root.sfs, zstd level 3):
  squash1–6 iterative; squash7 5,208,588,288 B; squash8 5,217,914,880 B;
  squash9 POISONED (captured a 0-byte script during a stdin mishap —
  discarded); squash10 5,217,918,976 B; squash11 5,237,342,208 B
  (X11/theme round); squash12 = build 15 (same size, profile-select
  text change only).

### Step 3 — ISO builds
- host-build-iso.sh: stages a copy of archlive, appends the
  [bayouos-local] repo, runs mkarchiso inside the build chroot under a
  private mount namespace. TRAP: a stale mkarchiso work dir makes the
  next run exit 0 WITHOUT rebuilding — rm -rf it before every build.
- Builds 1–15 all write distro/out/bayouos-2026.11.27-x86_64.iso.
  Build 13 = 9,646,153,728 B; build 14 = 9,665,404,928 B;
  build 15 = 9,665,355,776 B.

### Installer bugs found + fixed during install tests (#1–#18)
1. Branding slideshow key missing → slideshow.qml added.
2. unpackfs loop-mount fails on the live overlayfs → bayouos-unpack-
   prepare bind-mounts the lower sfs path (dontChroot, before unpackfs).
3. Install scripts missing from the target → copied into the payload
   skeleton + stratum calamares dirs (755).
4. mkarchiso strips exec bits → profiledef.sh file_permissions entries
   (RULE: every new airootfs script needs one).
5. machineid chroot failure — a plain chroot sees only the Bedrock
   skeleton → bayouos-chrootprep bind-mounts stratum usr→usr, usr/lib→
   lib/lib64; bayouos-chrootcleanup unmounts before umount;
   machineid.conf = systemd:true, dbus:false.
6. users module: sudoers.d missing in skeleton etc → seeded.
7. snapper needs --no-dbus + seeded /etc/conf.d/snapper and
   /etc/snapper/configs in the skeleton etc.
8/10. Initramfs defects: skeleton /lib/modules holds the real module
   trees; chroot-prepare captures them into a private staging bind
   BEFORE overlaying usr/lib, and binds stratum usr/bin → target/bin
   (without it mkinitcpio's ldd silently produced library-less,
   unbootable images — exit 0 is NOT proof; a boot is). New job
   bayouos-initcpioall runs mkinitcpio -P and asserts all three
   default images non-empty.
9. grub-mkconfig empty → skeleton /etc/grub.d seeded from the stratum.
11. Malformed fstab lines: in the installer chroot, blkid resolved to
    busybox (ignores -o value) → fixed by the /bin bind (util-linux).
12. M0 spike leftovers (m0-verify.service + guest sysrq scripts) powered
    the system off ~41 s into every boot → purged from the payload by
    explicit filename.
13. sudo broken: /etc/sudoers is a Bedrock [global] etc file and only
    existed in the stratum etc → moved into the payload skeleton etc.
14. pacman broken: systemd mounts Calamares' @var over the stratum
    /var, hiding /var/lib/pacman → stratum var content copied into the
    payload skeleton /var.
15. Boots to multi-user: stratum default.target repointed to
    graphical.target in the payload.
16/17. UNIFIED ROOT CAUSE: at runtime Bedrock serves only [global]-
    listed files from the shared (skeleton) /etc; everything else
    resolves to the init stratum's /etc. Calamares writes to the
    skeleton, so non-global artifacts (systemd enablement incl.
    display-manager.service, sudoers.d, snapper configs, sddm config)
    were invisible after install → no SDDM, no sudo. FIX:
    bayouos-etc-mirror (dontChroot, after bootloader): merges the
    installer-written dirs/files from skeleton etc into stratum etc,
    with assertions. Proven by host simulation, then by builds 12–15.
18. User home subvolume dirs root-owned: a btrfs subvolume's root inode
    keeps its creator's ownership and hides the mountpoint chown →
    the app launcher was empty (kbuildsycoca6 could not write
    ~/.cache). FIX: bayouos-homesubvols chowns the subvolume roots via
    the top-level mount + the .local intermediates. Proven by a host
    btrfs simulation, then by builds 13–15 disk forensics (UID 1000).

### Install-test verdicts
- Build 10: first full install pass. Build 11: first clean unpatched
  install (exposed #16/#17). Build 12: clean; console suite all green;
  exposed #18. **Build 13 (2026-11-27 ~10:40 CST): M2 PASS** — "All
  done.", no failure dialog, SDDM up, Plasma login, launcher
  populated, suite green (brl = arch/bedrock/debian, pacman, sddm/
  firewalld/NetworkManager active, sudo, snapper, apt-listbugs).
- Logo white-corner fix (owner's request): the Gator Roundel is now a
  512×512 RGBA PNG (transparent corners) in all four locations
  (Calamares branding, airootfs pixmaps, payload stratum pixmaps,
  branding staging).

### X11 round (owner's pick 2026-11-27 10:43: X11 default)
- Plasma 6.8 dropped the X11 session upstream; Arch ships no kwin-x11.
  Restored via AUR kwin-x11 6.7.5-5 (pinned snapshot + KDE tarball,
  sha256-verified) + local package bayouos-plasma-x11-session (start-
  plasma-x11 + plasmax11.desktop extracted from Arch's 6.7.5 archive
  packages). Co-install check vs kwin 6.8.3: 0 file overlaps.
- Theme round (owner's asks 10:57–10:59): local package
  bayouos-theme-chromeos harvested from the owner's own host install —
  ChromeOS-dark look-and-feel, ChromeOS desktop theme + Aurorae,
  Tela/Tela-dark/Tela-light icons, Vimix cursors, Kvantum; the LnF
  layout's default wallpaper patched to the BayouOS swamp image;
  /etc/skel kdeglobals seeds LookAndFeelPackage for new users.
- **Build 14 confirmation install: install clean, X11 session fatally
  broken, three layers.** (1) bayouos-profile-select wrote the session
  BASENAME into SDDM state.conf; SDDM matches the FULL PATH — fixed
  and proven on the test disk. (2) Plasma 6.8.3 dropped
  plasma-workspace-x11.target (restorable from 6.7.5; kcminit is gone
  entirely and not needed). (3) FATAL: libkscreen 6.8.3 ships NO X11
  backend — only KScreen::WaylandBackend is compiled in; upstream
  removed the XRandR backend, so plasmashell sees zero screens and
  segfaults in a loop on X11 (kwin_x11 itself runs fine; xrandr shows
  the display healthy). Reproduced with the stock Breeze theme too.
  Conclusion: Plasma 6.8's shell is Wayland-only; the AUR kwin route
  cannot give a working X11 Plasma desktop.
- **DECISION (owner, 2026-11-27 12:12 CST): Plasma Wayland is the
  default session, Gamescope secondary.** Spec §2 row + §13 item 14
  updated (SPEC UPDATE 20). The X11 packages still ship but X11 is not
  the default and is not a working session on 6.8.

### Build 15 — final M2 configuration, FULL PASS (2026-11-27 ~12:40 CST)
- Only change vs build 14: bayouos-profile-select writes full paths —
  desktop /usr/share/wayland-sessions/plasma.desktop, Claw
  /usr/share/wayland-sessions/gamescope-session.desktop (squash12).
- Clean install → "All done.", no failure dialog. Disk forensics:
  profile-select carries the new paths as-installed; 6 initramfs
  images; grub default = linux-zen; user kdeglobals carries
  ChromeOS-dark; subvolume roots owned by UID 1000.
- First boot: SDDM preselects Plasma (Wayland) with no manual step;
  login lands on the ChromeOS-dark desktop with the alligator swamp
  wallpaper — the default a new user sees after the installer.
  Launcher All Applications populated; 169 entries in
  /usr/share/applications. Konsole suite all green: brl arch/bedrock/
  debian, bash 5.3.20-1, sddm/firewalld/NetworkManager active,
  sudo uid=0, snapper config "home", strat debian apt-listbugs runs.
- Screenshots: shot-desktop15.png, shot-apps15-1..5.png, shot-greeter
  frames in the test archive.

### USB (owner-authorized 2026-11-26; written 2026-11-27)
- Target re-verified before writing: /dev/sda, SanDisk 3.2Gen1,
  57.3 GB, partition label "VANILLA OS", not mounted.
- dd of build 15 (9,665,355,776 B) exit 0 (the stick took ~10 min in
  its final fsync flush — no errors). Read-back cmp of all
  9,665,355,776 bytes: CMP-EXIT:0 — byte-for-byte identical.
- **M2 is closed: installer proven, final configuration proven, USB
  written and verified.** Remaining before public release per plan:
  owner's own installs on desktop + Claw and a soak period.

## 2026-11-27 (afternoon) — Builds 16–19: deferred apps, HHD, Waydroid, Claw keyboard

### SPEC UPDATE 21 — on-screen keyboard: plasma-keyboard replaces Maliit

Dylan asked for a panel on-screen-keyboard toggle button on the Claw profile,
like the Onboard button on his PikaOS desktop, and it must force the keyboard
up on demand (games like PokeMMO never request one). Maliit is not in Arch's
official repos at all (AUR only, Qt5 stack). plasma-keyboard 6.8.3 is in extra
and version-matches the image's Plasma 6.8.3. Dylan chose plasma-keyboard
(2026-11-27 15:35 CST). Spec updated in both spec copies.

### Build 16 — deferred app set + HHD + Waydroid (confirmation: FULL PASS)

Bare-metal plan set by Dylan 2026-11-27 14:00 CST: build 16 with HHD + all the
deferred apps, Claw installed first, Secure Boot off for the soak.

- AUR vendored + pinned (PINNED, "Build 16 additions"): python-gevent-eventemitter,
  python-inputs, python-steam, hhd, hhd-ui, protonplus, protonup-qt,
  faugus-launcher, heroic-games-launcher-bin, waydroid-image. adjustor NOT
  built: hhd's PKGBUILD has replaces=('adjustor') — upstream merged it into HHD.
- build-aur.sh fixes: copy all upstream/ files (not just *.tar.*); skip the
  upstream-checksum grep when PINNED col4 is SKIP; the pkgver check now sources
  the PKGBUILD (handles indirection like ${_pkgver}).
- Waydroid itself is an official extra package — installed via the payload
  pacman transaction together with hhd, hhd-ui, protonplus, protonup-qt,
  faugus-launcher, heroic-games-launcher-bin, python-inputs, python-steam.
  waydroid-image built separately; system.img + vendor.img seeded at
  usr/share/waydroid-extra/images/ (~2.33 GB). The two SourceForge zips (~1 GB)
  and the Heroic .pacman binary (~112 MB) are NOT in git — over GitHub's
  100 MB file limit; re-downloadable, checksums in PINNED.
- ISO build 16: 10,987,503,616 bytes. Confirmation install (VM): "All done.",
  no failure dialog; forensics all green (waydroid/hhd binaries, seeded images,
  187 desktop files, subvolume roots UID 1000, grub default linux-zen); SDDM
  preselected Plasma (Wayland); Konsole suite all green, 188 apps. Waydroid
  reports "not initialized" — expected; first init is a bare-metal step.

### Build 17 — Claw keyboard button (confirmation: install PASS, toggle half-fail)

- plasma-keyboard installed into the payload (official extra).
- Toggle: usr/local/bin/bayouos-toggle-keyboard + a .desktop entry
  (Icon=input-keyboard-virtual). A Claw first-login service
  (bayouos-claw-first-login) sets kwinrc [Wayland] InputMethod to the
  plasma-keyboard desktop file and adds an org.kde.plasma.icon panel widget
  pointing at the toggle; profile-select's Claw branch enables the service
  globally and seeds kwinrc for existing users.
- Confirmation (Claw SMBIOS "Claw A1M"): install clean, SDDM preselected
  Gamescope, panel button present at first login, first tap showed the
  keyboard with nothing focused. Second tap did NOT hide it: the toggle
  called a setActive() method that does not exist on
  org.kde.kwin.VirtualKeyboard. Live enumeration in the guest: the interface
  has an `active` read-write PROPERTY, a read-only `visible` property, and a
  forceActivate() method. Property-based toggling proven live in the guest.

### Build 18 — DEFECTIVE SQUASH, discarded untested (process incident)

The first re-squash ran mksquashfs as the unprivileged user. It exited 0 but
stored ~90 permission-restricted files EMPTY ("Failed to read file" warnings)
and came out 826 MB light. Caught by the size diff + a file-by-file comparison
before any install test. RULE: mksquashfs for the payload runs as root, and
size parity + zero "Failed to read" lines are checked before an ISO is built.

### Build 19 — toggle fix (confirmation: FULL PASS)

Toggle v2 reads `visible`; sets the `active` property false to hide, or true
plus forceActivate() to show. Root re-squash: 6,560,755,712 bytes, zero
"Failed to read". ISO build 19: 10,987,839,488 bytes.
Confirmation (Claw SMBIOS): "All done."; SDDM preselected Gamescope; panel
button present; full cycle on the shipped build — tap up, tap down, tap up.
Spot suite green; kwinrc carries the InputMethod line; first-login marker
present. USB rewritten with build 19 (dd exit 0; read-back cmp in progress
at log time).
USB verification completed 2026-11-27 ~17:05 CST: read-back cmp exit 0 — all 10,987,839,488 bytes on the stick identical to the build 19 ISO.

## 2026-11-27 (evening) — BUG #19: installed system does not boot via GRUB on bare metal; three installer fixes

**Bug #19.** First bare-metal install (desktop, build 19 ISO): Calamares
completed, but first boot failed at GRUB for every kernel entry:
`grub_verifiers_open:156:premature end of file /@/boot/vmlinuz-linux-zen`.
The installed files are intact (vmlinuz-linux-zen is exactly 18,735,616
bytes; Linux reads them fine) — GRUB 2.16's Btrfs reader short-reads the
large boot files on the installed filesystem. Ruled out on the live
system: block-group-tree (dump-super incompat_flags 0x371, not set),
compression (kernel extent is not stored encoded), and file damage
(sha256-stable across a true physical rewrite). The coreutils `cp`
reflink default also faked an early "rewrite" test — z.new shared the
original extent, so nothing had actually been rewritten.
Why the VMs missed it: every install test booted the installed disk by
QEMU direct kernel boot because the rig's GRUB menu ignored Enter, so
GRUB never read the installed kernels until bare metal. Verification
rule going forward: install tests must boot through GRUB itself.

**Workaround proven on the desktop the same night:** kernels + initramfs
+ microcode copied to the FAT ESP and booted from there (GRUB command
line), then made permanent with a "BayouOS ESP" entry in
/etc/grub.d/40_custom as the default; a pacman hook
(bayouos-sync-boot) refreshes the ESP copies on kernel updates. The
desktop now reboots unattended into BayouOS (verified 2026-11-27 18:29).

**SPEC UPDATE 22 — installer fixes (this commit):**
1. Boot layout: the ESP is 2 GiB and mounts at /boot (was 512 MiB at
   /boot/efi) — partition.conf. Kernels, initramfs and /boot/grub all
   live on FAT where GRUB reads them natively; fstab and grub-install
   follow the mount point automatically. Spec section 7.1 updated in
   bayouos-spec.md and build-spec.md.
2. Live image auto-starts the graphical installer: new
   bayouos-live-installer.service + /usr/local/bin/bayouos-live-installer
   (Xorg on vt2 + Calamares), enabled in the live airootfs; tty1 keeps
   the root shell for troubleshooting. The live /etc/motd is rewritten
   as user instructions (it previously showed builder notes about the
   Bedrock hijack and sent users to a nonexistent `brl` command).
3. Live image networking: NetworkManager.service is enabled in the
   live airootfs (it was installed but never enabled, so the installer
   ran offline and the Welcome page stalled on its internet check).
   Ethernet is automatic; the MOTD documents nmtui for Wi-Fi.

Status: fixes are in the profile for the next build (build 20). A full
ISO rebuild + VM install test booting through GRUB is still owed — the
build rig (payload, M0 disk, ISOs) was on the desktop disk erased by
this install and must be rebuilt first. The boot mechanism itself is
proven on bare metal (see the workaround above).

## 2026-11-27 (late evening) — Bedrock boots straight into Arch

Dylan: after installation he had to pick the stratum at Bedrock's boot
menu every time. The payload's bedrock.conf already carried
`default = arch:/sbin/init`, but also `timeout = 30`, and Bedrock's
init script (strata/bedrock/sbin/init lines 300-304) only takes the
default immediately when the timeout is 0; with 30 it shows the menu
and waits out the countdown unless a number is typed.
Fix: bayouos-bedrock-finalize.sh (installer, chrooted in the target)
now rewrites the [init] timeout to 0 and asserts both the timeout and
the arch default landed in the target's bedrock.conf. Dylan's desktop
got the same one-line change by hand the same night. The payload-side
copies of the finalize script sync when the build rig is rebuilt.

## 2026-11-27 (evening) — Login screen: ChromeOS SDDM theme

Dylan: the login screen showed the stock SDDM theme, not ChromeOS.
Two halves, both in this commit:
- bayouos-theme-chromeos (pkgrel 3) now also ships the SDDM theme:
  upstream vinceliuice/ChromeOS-kde sddm/6.0/ChromeOS from the
  pinned-commit archive (sha256 0e25bc8e...), installed to
  usr/share/sddm/themes/ChromeOS.
- New installer step shellprocess@bayouos-sddmtheme (after
  displaymanager, before etc-mirror): writes [Theme]
  Current=ChromeOS to sddm.conf.d/10-bayouos.conf in both etc
  layers — only when the theme is present in the target, with a
  loud warning otherwise, so installs made before the theme
  package rebuild keep the stock greeter instead of pointing at
  a missing theme.
Takes effect on installs once the payload is re-woven with the
rebuilt theme package (build rig rebuild). Spec section 8 records
the login theme as part of the default look. Committed via the
GitHub connector from Lumen's VM (the desktop clone was offline).

## 2026-11-27 (evening) — Grok Bot actually packaged; KWallet + lock popups off

Two Dylan catches from the first bare-metal install:

1. **Grok Bot was never preinstalled.** It entered spec section 8
   on 2026-11-26 but no package or weave step ever implemented it,
   so builds 13-19 shipped without it. Fix: new local package
   distro/aur/grok-bot — the official Linux .deb (Grok Bot 1.3.0,
   stable channel build bfb37296, sha256 87b046b6...) repackaged
   for Arch (app under /opt/Grok Bot, /usr/bin/grok-bot symlink,
   chrome-sandbox 755; the .deb's AppArmor profile is Debian-only
   and dropped). bayouos-bedrock-finalize.sh now ASSERTS the
   desktop entry and binary are in the target, so a future build
   cannot silently ship without it again.
2. **No KDE Wallet, no locking popups.** New installer step
   shellprocess@bayouos-nowallet writes system-wide xdg config
   into both etc layers: kwalletrc [Wallet] Enabled=false (the
   wallet subsystem never starts and never prompts; the package
   itself stays because Plasma's kio links its library) and
   kscreenlockerrc Autolock=false / LockOnResume=false (screen
   may blank, it never locks or asks for a password on wake).

Both take effect on installs once the payload is re-woven with
the grok-bot package built in (build rig rebuild). Committed via
the GitHub connector from Lumen's VM.

## SPEC UPDATE 23 — 2026-11-27 (build 19.1 patch: the missing apps)

The first bare-metal install (build 19, ouijabored66's desktop)
surfaced four more spec'd items that had never actually landed,
the same failure class as Grok Bot: Waydroid's package and seeded
images were in the payload but nothing ever ran `waydroid init`
or enabled waydroid-container; Cider, LibreOffice, and PokeMMO
were absent entirely. Fixes, all verified present in the patched
image's trees before re-squashing:

- Waydroid finisher: `distro/bedrock/waydroid-firstboot/` — a
  first-boot oneshot that runs the init against the seeded images
  and enables the container, then disables itself. The same steps
  were run by hand on ouijabored66's installed desktop, which
  brought its Waydroid up (initialized, container enabled).
- LibreOffice Still (full suite) added to
  `distro/archlive/packages.x86_64`; installed on the desktop and
  into the patched payload as a registered package.
- PokeMMO: official portable client placed at /opt/pokemmo with a
  desktop entry, desktop + patched image (user-writable tree; the
  client self-updates).
- Free Radio: ouijabored66 directed the radio ship as the
  standalone app from its .deb, completely separate from Cider
  (spec section 8 corrected accordingly). New local package
  `distro/aur/free-radio` (0.3.3, from the project's v0.3.4
  release); installed on the desktop and into the patched image
  with its GTK/GStreamer dependencies, which also joined
  `packages.x86_64`.
- Cider: ouijabored66's purchased .deb (v4.0.17) landed the same
  night; installed on his desktop and into the patched image,
  alone — no plugins bundled. Local package `distro/aur/cider`
  (owner-supplied source file; the .deb itself is never
  committed).

The 19.1 image was produced by patching the build-19 ISO (profile
delta d8c2309..f309858 synced into the live tree; payload additions
placed into the extracted woven tree; both squashfs images rebuilt
as root; ISO rebuilt with xorriso replaying the original boot
structures) and published as split parts on a GitHub Release. A
clean build 20 from the rebuilt rig must reproduce all of it from
the repo alone.

## SPEC UPDATE 24 — 2026-11-27 (SDDM theme hotfix; build 19.2)

- First bare-metal install of build 19.1 (desktop, RX 6700 XT):
  the installer ran fine and the system booted normally, but the
  SDDM greeter drew a black screen — SDDM active, text console
  fine, same across reboots. Build 19's stock greeter worked on
  this hardware; the only install-time delta touching the
  greeter is the ChromeOS theme selection added in c821ee9.
  Suspected, not proven (no greeter log captured yet).
- Hotfix: `bayouos-sddmtheme.sh` now selects nothing — installs
  keep the stock greeter. The ChromeOS theme files still ship in
  the theme package. Re-enable only after a greeter log proves
  the theme loads. Spec §8 annotated to match.
- Build 19.2 = the 19.1 image with only this step changed
  (patched on the Claw from the verified 19.1 stick read-back;
  payload untouched).
- Correction to SPEC UPDATE 23's wording: the GitHub Release
  upload did not happen — ouijabored66 chose the USB write
  first; the split parts remain staged on the desktop.
- The 19.1-installed desktop still needs the manual unpick on
  its console (move /etc/sddm.conf.d/10-bayouos.conf aside,
  restart sddm) until it is reinstalled from 19.2.

## SPEC UPDATE 25 — 2026-11-27 (ChromeOS SDDM theme actually fixed; build 19.2)

- SPEC UPDATE 24's stock-greeter hotfix is REVERTED at
  ouijabored66's direction ("I want the ChromeOS login theme, not
  the stock — fix the ChromeOS theme login"). The sddmtheme step
  again selects ChromeOS; the theme itself is fixed instead.
- Root cause (proven, not suspected): the upstream sddm/6.0
  theme's Main.qml is a Plasma 5-era port. It instantiates
  `VirtualKeyboardLoader` and reads `inputPanel.keyboardActive` /
  `inputPanel.showHide()` — Plasma 6 removed that type (the stock
  Breeze theme now ships a local `VirtualKeyboard` component with
  `keyboardVisible` / `toggle()`). Nothing in the image provides
  VirtualKeyboardLoader (all QML module qmldirs searched), so the
  greeter's root object fails to build: SDDM active, black
  screen, console fine. A/B load test in a chroot of the 19.1
  payload (payload's own qml runtime): unpatched theme — "Did
  not load any objects", exit 2; Breeze control — loads; patched
  ChromeOS — loads and runs like Breeze. Every other import of
  the theme (Kirigami, libplasma, plasma5support, Qt5Compat,
  breeze-components) is present in the payload; file modes were
  fine.
- Fix: theme package pkgrel 4 — vendored VirtualKeyboard.qml +
  QtVirtualKeyboard.qml (from plasma-workspace 6.8's stock breeze
  theme, LGPL) installed into the ChromeOS theme dir, and the
  three stale references in Main.qml renamed via sed in
  package(). Build 19.2 = the 19.1 image with the patched theme
  files in the payload (patched on the Claw; payload re-squashed
  as root; nothing else changed).
- Still owed for the 19.1-installed desktop: reinstall from 19.2,
  or copy the two QML files + patched Main.qml into its theme dir
  by hand.

## SPEC UPDATE 26 — 2026-11-28 (SDDM login rebuilt from stock Breeze; build 19.3)

- Build 19.2's login screen STILL failed on the Claw install,
  even with SPEC UPDATE 25's VirtualKeyboardLoader patch (which
  passed a QML load test in a chroot). The upstream ChromeOS
  theme evidently carries a second fault; it was never isolated
  because no greeter log was captured from a failed boot.
  Recorded honestly: a load test is not a render test.
- At ouijabored66's direction ("build the ChromeOS login from
  the stock theme"), the SDDM theme named ChromeOS is now the
  STOCK BREEZE theme — the exact QML that rendered on his
  desktop under build 19 — dressed as ChromeOS: upstream
  background.jpg + default-logo.svg, accent color #1A73E8 and
  background path in theme.conf, Name=ChromeOS in
  metadata.desktop. Theme package pkgrel 5 builds it by copying
  the build system's breeze theme (makedepends plasma-workspace)
  and applying the dressing; the pkgrel 4 vendored
  VirtualKeyboard pair is dropped (breeze ships its own). The
  installer sddmtheme step is unchanged (Current=ChromeOS).
- Build 19.3 = the 19.2 image with this theme swapped into the
  payload (patched on the Claw; payload re-squashed as root;
  nothing else changed).
- Separate known bug, not fixed in 19.3: the live installer's
  internet connection dropped mid-install on the Claw install
  (reported 2026-11-28). To be diagnosed from the installed
  system's logs before the next build.

## SPEC UPDATE 27 — 2026-11-28 (first-boot friction removed; build 19.3 final)

- Bedrock init menu: ouijabored66's Claw install from 19.2
  still demanded "press 1, Enter" at every boot — the
  installer-side finalize rewrite of bedrock.conf timeout
  (1b38a3a) did not land there. The payload now ships
  `timeout = 0` directly: weave-guest-stage3.sh rewrites it in
  the woven tree before the squash and asserts the result.
  Installs boot straight into Arch with nothing typed.
- systemd-firstboot: the blue console "Initial Setup /
  Welcome to BayouOS!" screen that demanded a typed timezone
  BEFORE the installer (ouijabored66's photo, 2026-11-28) is
  systemd-firstboot, triggered because the payload and live
  machine-id start as "uninitialized". It is now masked
  (symlink to /dev/null) in the payload's arch stratum via
  weave-guest-stage3.sh, and in the live profile's airootfs
  (applied to the profile tree; the symlink syncs to this repo
  with the next full clone push — the connector cannot carry
  symlinks). The Calamares installer's own timezone page is
  unchanged, at ouijabored66's direction.
- Build 19.3 (final) = 19.2 + the SPEC UPDATE 26 login +
  this update's two fixes, patched on the Claw (payload
  re-squashed as root; ISO sha512 verified).

## SPEC UPDATE 28 — 2026-11-28 (the append bug; build 19.4)

- ROOT CAUSE of the "no changes took effect" install tests
  (19.2 login still black; 19.3 bedrock prompt + firstboot
  still present): mksquashfs APPENDS to an existing output
  file unless -noappend is given. The Claw payload rebuilds
  re-squashed into the same filename, so every changed file's
  OLD copy stayed in front and the new copy was buried as a
  *_1 duplicate ("Source directory entry ... already used"
  warnings in the rebuild logs). Installs faithfully laid
  down the stale files. The airootfs squash already used
  -noappend; the payload squash did not. Rules from now on:
  every mksquashfs runs -noappend (weave-guest-stage3.sh
  hardened here too), and every rebuild verifies the SHIPPED
  ISO's own files (bedrock.conf value, theme presence, no
  duplicate entries) — not the working trees.
- welcome.conf: the internet check is removed from the
  welcome page requirements. The install is fully offline
  (pre-woven payload); the check was the only network-linked
  step that could stall an install when the connection
  dropped mid-install.
- Build 19.4 = 19.3 contents + this update, packed fresh:
  shipped-file verification passes (timeout = 0, dressed
  Breeze ChromeOS login, firstboot masked, no duplicates).

## SPEC UPDATE 29 — 2026-11-28 (bug #20: no sddm user on installs; build 19.5)

- SYMPTOM (19.4 desktop install): installer, Bedrock skip and
  firstboot fixes all pass; login screen black, no login box.
  The sddm journal on the installed system shows the display
  server starting and the ChromeOS theme config loading, then:
    getpwnam_r("sddm") username not found!
    Failed to find the sddm user
    sddm-helper exited with 3 / Greeter stopped
  An A/B run of the real sddm-greeter-qt6 inside the payload
  (ChromeOS and stock Breeze) rendered fine — the greeter and
  themes were never the problem on 19.4.
- ROOT CAUSE: /etc/passwd and /etc/group are Bedrock [global]
  files served from the skeleton etc. The skeleton copies are
  Bedrock's weave-time merge of the strata passwd files.
  Package users created in the arch stratum after that merge
  (sddm 960, polkitd 102, avahi, cups, flatpak, fwupd, saned,
  dnsmasq, passim, pcscd) exist in the stratum passwd but not
  in the skeleton one, so they do not exist at runtime.
- FIX: new installer step shellprocess@bayouos-passwdmerge
  (after etcmirror, before chrootcleanup): merges every
  stratum passwd/group/shadow/gshadow entry whose name is
  missing from the target's skeleton files, verbatim (uid/gid
  preserved). Hard-fails the install if sddm is still missing
  afterwards. Simulated against a fake target before the
  rebuild: sddm/polkitd/avahi merged, installer user intact,
  skeleton entries preserved, no duplicates.
- Build 19.5 = 19.4 + this step (airootfs-only change; the
  payload is untouched).

## SPEC UPDATE 30 — 2026-11-28 (bug #21: installer ran the Calamares sample script; build 19.6)

- SYMPTOM: Dylan's 19.5 install ran to the passwdmerge position,
  then failed: "Command /usr/local/bin/slowloris finished with
  exit code 127 — No such file or directory". The install did
  not complete; the bug #20 fix never got to run.
- ROOT CAUSE: SPEC UPDATE 29 added shellprocess@bayouos-passwdmerge
  to the exec sequence and shipped its config file, but did NOT
  add the matching entry to settings.conf's instances: list.
  With no instance registered, Calamares fell back to the
  module's upstream default config
  (usr/share/calamares/modules/shellprocess.conf) — Calamares'
  own documentation sample, whose script: list is live and
  includes the example command /usr/local/bin/slowloris.
- FIX: (1) settings.conf: register the bayouos-passwdmerge
  instance (id/module/config/weight); the comment now reads
  Twelve instances. (2) The profile now overrides
  usr/share/calamares/modules/shellprocess.conf with the sample
  script replaced by a single "/usr/bin/true", so an unbound
  shellprocess instance can never run the sample again.
- VERIFY BEFORE BUILD: a checker over the airootfs tree —
  every shellprocess@ step in the sequence resolves to a
  registered instance and an existing config, and the default
  config is safe: PASS (12/12). Shipped-file verification of
  the rebuilt ISO as usual (instance present in the shipped
  settings.conf, no slowloris in the shipped default config).
- Build 19.6 = 19.5 + these two config fixes (airootfs-only
  change; the payload is untouched).

## SPEC UPDATE 31 — 2026-11-28 (app set: Internet Radio Turner 0.3.5 in, Cider out, abcde + yt-dlp added; build 19.7)

- DIRECTION (ouijabored66, after the 19.6 public release): swap the
  bundled radio app to the renamed Internet Radio Turner 0.3.5,
  remove Cider from the image, and include the CD ripping tools and
  yt-dlp — he had noticed abcde and yt-dlp were not there.
- FINDING: the 19.x payload (unchanged since 19.4) had K3b,
  cdparanoia, flac, lame, vorbis-tools and ffmpeg, but abcde and
  yt-dlp — both in spec §8 — had never landed in any build. abcde
  is AUR-only in Arch now (not in the repos the weave installs
  from); yt-dlp was a hand-place step with no shipped check.
- RADIO: the arch stratum's radio app files were replaced with the
  contents of internet-radio-turner_0.3.5_all.deb (desktop entry
  Name=Internet Radio Turner, app version 0.3.5 verified in the
  shipped payload).
- CIDER REMOVED: usr/bin/cider, usr/lib/cider, usr/share/doc/cider,
  the lintian override, and the two Tela theme icons for it were
  deleted from the payload. Verified: zero paths matching "cider"
  in the full listing of the shipped payload squashfs. (First-pass
  verification used targeted unsquashfs -l exit codes and reported
  a false "cider shipped" on leftover doc/icon files; absence
  checks now use full-listing greps.)
- YT-DLP: official binary, release 2026.11.23, sha256
  e8665ed64d6b9172773e812f891fb707a0cb1ee8d9ef4fc1acb00cabee4c5256,
  verified against the release SHA2-256SUMS before install and
  hash-verified again inside the shipped payload.
- ABCDE: 2.9.3 (latest official tarball, abcde.einval.com)
  file-installed (usr/bin/abcde, cddb-tool, /etc/abcde.conf, man
  pages). The shipped config defaults CDDBMETHOD=cddb with the
  gnudb URL — freedb is defunct and the image has no MusicBrainz
  Perl modules (no libdiscid). TODO for the rig rebuild: package
  abcde properly instead of the file install.
- VERIFY: shipped-file verification on the rebuilt ISO passed —
  internal airootfs sha512 OK; 19.6 installer fixes intact
  (passwdmerge instance registered, no slowloris, no internet
  check); bedrock timeout = 0; ChromeOS theme present; radio
  0.3.5 in; Cider out; yt-dlp hash match; abcde 2.9.3 + config in.
- Build 19.7 = 19.6 + payload app-set changes only (installer and
  airootfs otherwise untouched). ISO 11,727,011,840 bytes, sha256
  be398fb58b97b83e6c698294b4fede9715bc40da37620e3ed79d68522e801539.
  Release v19.7 supersedes v19.6 on GitHub; the ISO is hosted as
  one file at archive.org/details/bayouos-19.7.

## 2026-11-29 ~04:55 UTC - Desktop DVD launcher is a standing default

- At ouijabored66's direction (2026-11-28 evening): the Desktop
  "DVD" launcher is a default in every build from 19.8 on, not a
  one-off. It ships in the skeleton (etc/skel/Desktop/DVD.desktop +
  etc/skel/bin/bayouos-open-dvd): at click time it resolves whatever
  disc is in the drive (first mount under
  /bedrock/strata/debian/run/media/<user> containing VIDEO_TS,
  falling back to the /dev/sr0 mount) and opens that folder, ready
  for the "Rip DVD to library" service menu. Spec 8.4 added.
- Proven live on the desktop install the same evening.

## 2026-11-29 ~05:00 UTC - Classic desktop icons are standing defaults

- At ouijabored66's direction (2026-11-28 evening): every build
  from 19.8 on ships the classic Desktop icon set in the skeleton:
  My Computer (Dolphin at /), Networking (remote:/), Internet
  (Chromium), Trash Bin (trash:/), alongside the DVD launcher
  (spec 8.4). Spec 8.5 added. Placed live on the desktop install
  the same evening.

## 2026-11-30 ~00:25 UTC - Build 19.8 ships (SPEC UPDATE 32)

Build 19.8 is the gap-audit build. On 2026-11-28 ouijabored66
found Bitwarden missing from his menus; a full audit of the spec
against the shipped 19.7 payload listing (481,019 files) found
more: no Flatpaks had ever shipped (no /var/lib/flatpak tree at
all), and cdrdao + dvd+rw-tools were missing from both the ISO
and the desktop install. 19.8 closes the audit and adds the rest
of ouijabored66's 2026-11-28/29 directions. Method: patch-in-place
on the Claw (payload tree from 19.7, re-squashed as root with
-noappend, xorriso replay), same as 19.7.

- **Result:** bayouos-19.8.iso, 15,604,318,208 bytes, sha256
  3924420d7ff1ffae3e50f6b68f591bdd9e9d0b45bc13bd935d07140b0d2e07b4.
  claw-rebuild9 verification: zero FAIL lines; every 19.7 check
  plus all 19.8 checks pass against the shipped payload itself.
  USB stick written from the Claw and cmp-verified byte-for-byte
  (USB-CMP-OK). Internet Archive upload (bayouos-19.8) running
  from the Claw; GitHub release + README link follow it.
- **Packages added (Arch, pacman-registered in the tree):**
  bitwarden 2026.3.1-2 + bitwarden-cli 2026.2.0-1 (closure incl.
  electron39, argon2, nodejs-lts-jod, semver arch=any — the
  resolver must try x86_64 then any across core/extra/multilib),
  discord 1:1.0.171-2, jellyfin-server + jellyfin-web 12.4-1
  (service enabled), cdrdao 1.2.6-3, dvd+rw-tools 7.1-13,
  handbrake-cli 1.11.2-1 + libdvdcss 1.6.0-1, bluez-utils.
- **Flatpaks baked at build time** into the system tree:
  io.github.kolunmi.Bazaar, com.usebottles.bottles,
  io.github.unknownskl.greenlight (Flathub).
- **Battle.net — final proven recipe (Wine only, no Lutris; the
  build hard-fails if a lutris path is staged):** prefix created
  and installer run with the tree's own Arch Wine 11.22;
  ShowCrashDialog=0 written right after wineboot; the two
  interactive installer screens (language Continue at (826,598),
  install-location Continue at (1167,541) on 1920x1080) were
  clicked through with xdotool — an unattended staging must
  click them or pre-seed the language, or it stalls forever.
  GE-Proton 9-27 ships as the runtime runner (GE-LAUNCH-OK);
  GE wineboot does not work here (wine-ge 8-26 hangs in
  Wow64Install; GE-Proton 9-27 fails kernel32 c0000135), so GE
  never builds the prefix. Launch test is part of done:
  LAUNCH-TEST-OK + GE-LAUNCH-OK in claw-battlenet.log.
- **Waydroid:** pacman entry registered (was file-installed);
  seed swapped from VANILLA to GAPPS (lineage-20.0-20260927,
  system.img 2,582,528,000 bytes). GMS is in
  /system/product/priv-app in this image, and the check must call
  /usr/sbin/debugfs by full path — the first GAPPS run aborted on
  exactly those two checker bugs while the image itself was fine.
  The desktop install's seed was swapped to the same GAPPS image.
- **Also in the image:** GeForce NOW launcher; Muse Chromium
  web-app launcher + icon; ai-desktop 0.5.0 skeleton venv (paths
  assume the username — rig rebuild should do first-boot venv
  creation); bluetooth.service enabled; KWallet Enabled=false in
  all layers (skeleton etc/xdg, stratum etc/xdg, etc/skel/.config)
  plus the installer nowallet step; firewalld default zone opens
  8096/tcp; Jellyfin Dolphin service menu; DVD rip service menu
  (HandBrakeCLI 1.11.2 has no --main-title — the script scans and
  picks the longest title); the §8.4 dynamic DVD desktop launcher
  and §8.5 classic desktop icons in the skeleton.
- **Build-chain lessons (do not relearn these):**
  - The step scripts gate on each other's log markers (cdfix
    waits for BATTLENET-DONE, jellyfin for CDFIX-DONE, nowallet
    for JELLYFIN-DONE, jellyfinmenu for NOWALLET-DONE, gapps /
    fwjellyfin / museapp / dvdrip for JELLYFINMENU-DONE, pinrip
    for DVDRIP-DONE, deskicons for PINRIP-DONE). The gates were
    audited against the markers each step actually writes before
    the final run; the earlier cascade failures were stale
    gate corpses, not step failures.
  - The Claw's systemd user manager cannot start new transient
    units (app.slice cgroup breakage under the Tailscale SSH
    session). Long build steps run as detached setsid/nohup
    scripts. Do not restart user@1000 (the graphical session).
  - Host-side existence checks on tree files with absolute
    symlinks false-fail (the discord "FAIL" was the checker, not
    the package). Verify inside the target root.
  - Jellyfin 12 API: adding a library path is POST
    /Library/VirtualFolders/Paths with a body that includes the
    library Name (MediaPathDto); POST /Library/Refresh is the
    scan trigger that works (per-item refresh does not scan new
    paths). Auth: Authorization: MediaBrowser Token="<key>".

## 2026-12-09 — Lock screen "password incorrect" fix (setuid unix_chkpwd)

KDE rejected the correct password on installed BayouOS because PAM's
`/usr/bin/unix_chkpwd` had lost its setuid bit. The 9p/tar copy or
patch-in-place re-squash likely dropped the bit. Calamares unpackfs
preserves the permissions it receives from the squashfs.

- Calamares finalize enforces root:root mode 4755 on the PAM helper
  through the Arch stratum bind and repairs other standard setuid-root
  binaries that exist and lack the bit.
- The archiso profile sets the live PAM helper to root:root mode 4755.
- weave-guest-stage3.sh (payload builder) sets and verifies mode 4755
  on the Arch stratum's unix_chkpwd immediately before mksquashfs.

This branch also swaps Bitwarden for 1Password and the `op` CLI.
This branch also bumps Grok Bot from 1.3.0 to 1.10.0.

## 2026-12-09 review fixes

- Set installed GRUB kernel parameters to `quiet` (found by Claude Code review).
- Set executable permissions for the Calamares password merge script in the live profile and working tree (both reviews, with the mode issue found by Codex review).
- Pass the guest-local Bedrock installer path to stage 1 (both reviews).
- Publish the woven payload only after a successful download and fail if retries run out (found by Codex review).
- Return the mkarchiso failure status before reporting ISO build success (found by Codex review).
- systemd-firstboot mask applied by patch-iso.sh to the live rootfs; repo symlink still to be added with git.
- Limit SDDM session updates to the `[Last]` section (found by Claude Code review).
- Remove two unused virtual keyboard QML files (found by Claude Code review).
- Order the live installer after `systemd-user-sessions.service` instead of `multi-user.target` to break the ordering cycle with its `WantedBy=multi-user.target` (found by Antigravity review).
- Accept the Grok Bot binary under the Arch stratum path (`/bedrock/strata/arch/opt/Grok Bot/grok-bot`) as well as `/opt`, since the chroot binds only the Arch `/usr` (found by Antigravity review).
- Call `/bedrock/bin/brl fetch` by absolute path in both Bedrock hijack scripts, because bare `brl` exits 127 before the first Bedrock boot (found by Antigravity review).
- Remove the stale `mkarchiso` work directory before running mkarchiso, since a leftover one makes it exit 0 without rebuilding (found by Antigravity review).
- Add `StateDirectory=bayouos` to the profile-select service so `/var/lib/bayouos` exists before `ExecStartPost` touches the marker (found by Antigravity review).
