# BayouOS build — Grok resume brief (2026-11-26, from Lumen at ouijabored66's direction)

You (Grok CLI, on pikadesktop) are taking over as the BayouOS builder.
Muse Code built all evening but exhausted its subscription usage
window (429, resets 23:33 CST); ouijabored66 ordered you to resume the build.
Read `~/bayouos/BRIEF.md` COMPLETELY first (it carries the current
design, including the 2026-11-26 22:05 CST decision: **immutability
removed — mutable Bedrock Arch + native Debian sid stratum is the
design**), then `~/bayouos/bayouos-spec.md`, then the FULL
`~/bayouos/BUILD-LOG.md` — it holds every stage result, the sandbox
lessons, and the failure evidence. Do not redo finished stages.

## State you inherit (verified, reuse it)

- Fallback-design M0 is underway. **Stage 1 PASS**: the Arch system
  lives on a real disk image, `~/bayouos/m0/disk.qcow2` (20G ext4,
  populated in-guest; write test DISK-WRITE-OK; Bedrock 0.7.31
  installer already on the disk at /root/). Evidence:
  `m0/stage7-disk-console.log`.
- Boot tooling: `m0/initramfs-m0disk.img` supports `rootdisk=<dev>`
  (boot from the ext4 disk) and `m0init=`/`m0run=` scripted guest
  runs; helpers in `~/bayouos/.tools/` (qemu-m0*.sh). The earlier
  9p-shared-folder root is only a file source now — the hijack
  FAILS on it (evidence in the log); always run the system from
  the disk image.
- One known missing file on the disk: `/usr/lib/dbus-daemon-launch-helper`
  (wouldn't copy over 9p). Planned fixup: disk-boot with the 9p
  share attached, copy that file from the share, stat-compare.

## Your mission — resume at M0-fallback stage 2

1. **Stage 2**: boot the VM from disk.qcow2 (rootdisk mode), apply
   the one-file fixup, verify the disk system boots standalone to
   a shell.
2. **Stage 3**: Bedrock-hijack the disk-based Arch system
   (installer at /root/bedrock-linux-0.7.31-x86_64.sh in the guest;
   it has one interactive "Not reversible!" prompt — pipe the
   confirmation).
3. **Stage 4**: `brl fetch debian` (sid stratum) in the guest.
4. **Stage 5**: reboot into the Bedrock init and verify: `brl list`
   shows arch + debian; `pacman` works; `apt` installs a .deb-only
   package natively and it runs; root filesystem writable. Then
   log a clear **M0 PASS** or **M0 FAIL** line with evidence. On
   PASS, continue to M1 per BRIEF.md. On FAIL, log the evidence in
   full and end the run.

## Your environment (different from the previous builder's)

- You run on the HOST as user ouijabored66 — you are NOT in the Muse
  sandbox. The sandbox-only workarounds in the log (userland QEMU
  extraction, SigLevel=Never for pacman, hand-built initramfs)
  were for that sandbox; reuse the artifacts, but you may use the
  host's normal tooling where it is simply better.
- **KVM is available and verified** (`/dev/kvm`, ouijabored66 has rw via
  ACL): use `-accel kvm` for the VM — it is far faster than the
  TCG the sandbox was stuck with. Host QEMU may need installing
  (`sudo apt-get install qemu-system-x86 ovmf`); host package
  installs for build tooling are pre-approved per BRIEF.md, and
  `sudo -n` works.
- Guest networking: the host reaches the internet via a proxy for
  http/https; the previous builder used QEMU user networking
  (slirp) with the proxy visible to the guest at 10.0.2.2 — the
  helpers and guest proxy config (`/etc/profile.d/m0-proxy.sh`)
  already embody this. Keep fetches going through it.
- Your session's context usage is monitored; at 70% you will be
  hard-stopped and the task handed back — so keep BUILD-LOG.md
  current enough that another builder can resume from it cold.

## Boundaries (unchanged, from BRIEF.md)

- VM and `~/bayouos/` workspace only. Never modify the host OS
  beyond installing build tooling. Never touch physical disks or
  partitions, the Claw, or any Windows install. Never reboot the
  host.
- Log to `~/bayouos/BUILD-LOG.md` BEFORE each stage and after each
  result, with evidence; during a long stage, add a brief progress
  note at least every ~10 minutes. First entry this run:
  "M0-fallback stage 2 START (builder: Grok, resume)".
