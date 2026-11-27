# BayouOS build brief — for Muse Code on pikadesktop

You are the builder for **BayouOS**, ouijabored66's custom Linux distro.
The full design spec is at `~/bayouos/bayouos-spec.md` — **read it
completely before doing anything.** The working notes with decision
history are in `~/bayouos/build-spec.md` if you need the "why" behind
anything. ouijabored66 has approved this build and wants progress tonight.

## DESIGN DECISION — 2026-11-26 22:05 CST (ouijabored66, supersedes the M0 below as originally written)

**Immutability is REMOVED from the BayouOS design.** No ArkDep
deployments, no read-only root, no deployment switching, no boot
counting. BayouOS is a **mutable Bedrock Linux**: Arch stratum +
native Debian (sid) stratum, updated normally with pacman/apt.
This is the fallback ouijabored66 pre-decided on 2026-11-26, adopted by his
direct order tonight after the Bedrock 0.7.31 hijack failed its
sanity checks on the spike's 9p shared-folder root ("Unable to
write to root filesystem") — a test-rig failure, but ouijabored66 chose
not to spend more time on the immutable variant. /home Snapper
snapshots REMAIN in the design (they were always /home-only).
Spec §12 records the decision; where the spec still describes the
immutable design, THIS NOTE WINS.

## Correction from Lumen (verified 2026-11-26 18:36, supersedes your env scan)

- **KVM IS available on the host.** `/dev/kvm` exists and an ACL grants user
  `ouijabored66` rw access — an open() test as ouijabored66 passed (`KVM-OPEN-OK`).
  NOTE: this applies host-side. Inside your sandbox /dev/kvm is
  hidden and sudo is blocked — the sandbox runs (4/5) correctly used
  userland QEMU with TCG. Keep doing that in-sandbox; if a step
  truly needs KVM or host privileges, log HOST-ACTION NEEDED and
  Lumen runs it from her shell.
- Host network egress is via the proxy for http/https — the VM
  needs the same proxy config or NAT'd http access for
  pacman/apt/brl fetches. Plan for that explicitly.

## Tonight's scope, in order

1. **M0 — Feasibility spike, FALLBACK DESIGN (do this first, it gates everything).**
   In QEMU (TCG, sandbox) prove Bedrock-on-Arch end-to-end:
   - Put a minimal Arch Linux system on a **real disk image**
     (qcow2 with a real filesystem — ext4 or btrfs) inside the VM.
     Do NOT use the 9p shared directory as the root filesystem:
     the hijack already failed there (evidence in BUILD-LOG.md and
     m0/stage6-hijack-console.log). One workable path: boot the
     existing 9p-root system with a blank qcow2 attached, mkfs the
     disk in-guest, copy the system over, boot from the disk. Your
     call on mechanics; the existing stage 1–5 assets (bootable
     Arch root at m0/root.x86_64, hand-built initramfs, .tools
     helpers) are yours to reuse.
   - Bedrock-hijack the disk-based Arch system and
     `brl fetch debian` (sid stratum).
   - Reboot the VM into the hijacked system (Bedrock init).
   - Verify: `brl list` shows arch + debian strata; `pacman` works;
     `apt` installs a .deb-only package natively and it runs; the
     root filesystem is writable and the system behaves like a
     normal mutable Bedrock install.
   - Log the verdict as a clear **M0 PASS** or **M0 FAIL** line with
     evidence. If it FAILS: write exactly what failed and the
     evidence into `~/bayouos/BUILD-LOG.md`, then END the run.
2. **M1 — Bootable live ISO** (only if M0 passes): create the
   archiso profile from spec §8/§9 in `~/bayouos/distro/`, build
   the ISO, prove it boots (UEFI) in QEMU. The ISO's installed
   system is the mutable Bedrock design above.
3. **M2/M3** (only if M1 passes and time remains): Calamares config
   + spec install layout into a VM disk (mutable Bedrock layout;
   /home as its own subvolume with Snapper per spec), then a normal
   update-flow test (pacman -Syu + apt update inside the strata).
   Bare-metal and Claw work (spec tests 8–9) are NOT tonight — they
   need ouijabored66 physically present.

## Hard boundaries

- **VM and `~/bayouos/` workspace only.** Never install BayouOS on, or
  modify, the host OS. Never touch physical disks/partitions, the
  Claw, or any Windows install. Never reboot the host.
- Root inside the VMs is pre-approved — the spike needs it.
- All AUR packages: read PKGBUILDs before building; pin versions in
  the repo as the spec requires.
- Keep every artifact, image, and script under `~/bayouos/`. Init a
  git repo there and commit the definitions as you go (spec §9:
  definitions in git before building).

## Logging (how ouijabored66 and Lumen will follow you)

- Append timestamped progress to `~/bayouos/BUILD-LOG.md` after every
  meaningful step: what you did, the evidence (command + key output),
  and the result. Write milestone verdicts as clear PASS/FAIL lines.
- If you get stuck on the same step for more than ~30 minutes, log the
  blocker and move to the next independent step instead of looping.

Start with M0 (fallback design) now.
