# BayouOS distro tree

`archlive/` is an archiso profile (releng-shaped) for the live ISO.
The installed system it is aimed at is the mutable Bedrock design:
Arch stratum plus a native Debian sid stratum. See `bedrock/`.

Build from a host that has `mkarchiso` (the M1 builder uses the Arch
chroot at `m0/root.x86_64`):

```
mkarchiso -v -w /tmp/bayouos-work -o distro/out distro/archlive
```

UEFI boot proof uses OVMF (`/usr/share/OVMF/OVMF_CODE_4M.fd`). The
live system writes `BAYOUOS-M1-LIVE` to ttyS0.
