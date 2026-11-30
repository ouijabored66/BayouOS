# BayouOS
A custom Arch-based Linux distro on Bedrock Linux with a native Debian stratum, KDE Plasma, and one image for desktop and handheld gaming.

## Download

**BayouOS 19.8 — download from the [v19.8 release](https://github.com/ouijabored66/bayouos/releases/tag/v19.8).**

The ISO is 15,604,318,208 bytes — too large for one GitHub release file, and a single-file upload to SourceForge or the Internet Archive over my connection would take far too long — so the release carries it in parts of about 1.95 GB each. Download all the `bayouos-19.8.iso.part-*` files plus `SHA256SUMS` from the release, then:

```
cat bayouos-19.8.iso.part-* > bayouos-19.8.iso
sha256sum -c SHA256SUMS
```

SHA256: `3924420d7ff1ffae3e50f6b68f591bdd9e9d0b45bc13bd935d07140b0d2e07b4`

Write the joined ISO to a USB stick, boot it, and run the installer. See the release notes for details and license terms.
