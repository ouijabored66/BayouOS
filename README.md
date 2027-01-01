# BayouOS

Arch plus Bedrock Linux, with a Debian stratum, XFCE, and the Calamares installer.

## Download

**BayouOS 19.8.3 fixed15** is on the Internet Archive:

https://archive.org/details/bayouos-19.8.3-fixed15

The ISO is 18,785,107,968 bytes. Pull it in parallel:

```bash
aria2c -x 16 -s 16 -k 1M -o bayouos-19.8.3-fixed15.iso \
  "https://archive.org/download/bayouos-19.8.3-fixed15/bayouos-19.8.3-fixed15.iso"
echo "f73d48c262f4e381c4014a29975e056333d83344fe6bc90535f678bf322776e2  bayouos-19.8.3-fixed15.iso" | sha256sum -c
```

Archive.org can take a while to turn the upload into a working download. The item page above is the stable link.

Write the ISO to a USB stick, boot it, and run the installer.

## fixed15

An unattended install passed all 9 checks on 2027-01-01.

- Debian is shown and enabled at boot. Members of `wheel` can `sudo apt`. A boot service restores the `messagebus` group so `dpkg` can finish.
- Bluetooth is enabled, and Blueman is on the bottom panel.
- OpenDeck 2.14.4 is installed, starts at login, and includes the VSDINSIDE Stream Dock plugin plus the USB permission rule.
- ai-desktop 0.5.0, systemd linger, OpenBot 0.98.1 autostart, and xfce4-terminal autostart are included. Grok Bot does not autostart. Battle.net is preinstalled through Wine.

SHA256: `f73d48c262f4e381c4014a29975e056333d83344fe6bc90535f678bf322776e2`
