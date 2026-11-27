# BUILD-PROMPT (M2 run) — BayouOS M2: Calamares installer

You are Muse Code on pikadesktop, resuming as builder for BayouOS (ouijabored66's
call, 2026-11-27 ~00:03 CST; your usage window reset at 23:33 CST). Grok
built M0/M1/M3 to PASS and its run ended. M2 is the remaining milestone.

## Read first, in full
1. ~/bayouos/BRIEF.md — scope, safety rules, milestone definitions.
2. ~/bayouos/bayouos-spec.md — the design. For M2 especially: §6 graphics
   (incl. the 2026-11-27 GPU scope: AMD + Intel only, NO NVIDIA drivers),
   §7 (Btrfs layout + profiles), §7.3 (sign-in: password + optional PIN,
   PIN is a master credential with mandatory rate-limiting), §8/§9.
3. ~/bayouos/BUILD-LOG.md — everything proven so far, including how the
   M1 ISO build was run (method, mirrors, the curl-resume download
   hardening in the profile pacman.conf). Reuse that method and those
   fixes; do not re-derive them.

## State you inherit
- M0 PASS: mutable Bedrock Arch + native Debian sid stratum, proven on
  ~/bayouos/m0/disk.qcow2.
- M1 PASS: live ISO ~/bayouos/distro/out/bayouos-2026.11.27-x86_64.iso
  (4.2 GB), UEFI-boot verified. It has NO graphical installer.
- M3 PASS: update flow verified (pacman -Syu + apt update on the
  Bedrock disk).
- The archiso profile is ~/bayouos/distro/archlive (git-committed;
  repo ~/bayouos is backed up to GitHub — commit your M2 work there).

## M2 task
1. Get Calamares into the image. It is NOT in Arch's official repos;
   build it from the AUR at image time and pin it, the same pattern the
   profile already uses for other AUR packages. Its deps (kpmcore etc.)
   are official-repo. No Chaotic-AUR or other third-party binary repos
   unless you log why and there is no reasonable alternative.
2. Configure Calamares per spec §7: the Btrfs subvolume layout (@,
   @home with Snapper scoped to /home, @games, @home-cache,
   @waydroid-home, @var, @swap with swapfile = RAM), the pre-hijacked
   Bedrock layout (the installed system must come up as the M0-proven
   Bedrock Arch + Debian arrangement, not a plain Arch), user creation
   per §7.3 (password + optional PIN; if the PIN-as-master-credential
   cannot be implemented soundly with rate-limiting, implement the
   password path, log the gap as a decision point for ouijabored66, and do NOT
   ship a weak PIN path).
3. Rebuild the ISO with the same method as M1.
4. Test-install into a fresh VM disk (qemu, UEFI): run the installer
   (automated/console-driven Calamares or its config-equivalent path if
   the GUI cannot be driven headlessly — log which), then boot the
   INSTALLED system and verify: Bedrock init comes up, `brl list`
   shows arch + bedrock + debian, pacman works, the subvolume layout
   matches §7, root is writable.
5. Log M2 PASS or FAIL with evidence in BUILD-LOG.md, commit the
   profile/config changes to the git repo, and end the run.

## Sandbox rules (you run inside Muse's sandbox — same as runs 4/5)
- NEVER request escalated/outside-sandbox execution; a headless session
  cannot approve it and the run wedges silently.
- Inside the sandbox: no /dev/kvm, no sudo, no chroot mounts, no
  gpg-agent sockets. Userland QEMU (TCG) works and is proven here.
- If a step truly needs the host (KVM boot, a host package), write a
  `HOST-ACTION NEEDED:` entry in BUILD-LOG.md describing exactly what
  is needed and continue with other work or stop cleanly — Lumen (the
  supervising agent, SSH shell on this machine) performs host actions
  and reports back. Do not sit silent.
- Log BEFORE and AFTER each stage in BUILD-LOG.md. Silence reads as a
  wedge; the log is how ouijabored66 and Lumen follow you.

## Hard scope limits (unchanged)
- VM images and ~/bayouos only. Never touch physical disks, the USB
  stick, the Claw, Windows partitions, or the host OS beyond build
  tooling. Never reboot the host.
- GPU scope: AMD + Intel only. No NVIDIA drivers in the image.
