#!/usr/bin/env bash
# shellcheck disable=SC2034
# BayouOS live/install ISO. Mutable Bedrock design (2026-11-26 22:05 CST):
# no ArkDep, no read-only root. The installed system is Arch + Debian sid
# via Bedrock; this live image carries that layout's scripts and branding.

iso_name="bayouos"
iso_label="BAYOUOS"
iso_publisher="BayouOS <https://bayouos.local>"
iso_application="BayouOS Live"
iso_version="$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y.%m.%d)"
install_dir="bayouos"
buildmodes=('iso')
bootmodes=('uefi.systemd-boot')
arch="x86_64"
# Headless QEMU reads ttyS0. tty0 stays so a display boot still works.
kernel_params_x86_64="console=ttyS0,115200 console=tty0"
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '3')
bootstrap_tarball_compression=('zstd' '-c' '-T0' '--auto-threads=logical' '-8')
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/root"]="0:0:750"
  ["/usr/bin/unix_chkpwd"]="0:0:4755"
  ["/usr/local/bin/bayouos-boot-marker"]="0:0:755"
  ["/usr/local/share/bayouos/bedrock/hijack-and-fetch.sh"]="0:0:755"
  ["/usr/local/bin/bayouos-profile-select"]="0:0:755"
  ["/usr/local/bin/bayouos-live-installer"]="0:0:755"
  ["/usr/local/share/bayouos/calamares/bayouos-bedrock-finalize.sh"]="0:0:755"
  ["/usr/local/share/bayouos/calamares/bayouos-passwdmerge.sh"]="0:0:755"
  ["/usr/local/share/bayouos/calamares/bayouos-homesubvols.sh"]="0:0:755"
  ["/usr/local/share/bayouos/calamares/bayouos-snapper.sh"]="0:0:755"
  ["/usr/local/share/bayouos/calamares/bayouos-swap.sh"]="0:0:755"
  ["/usr/local/share/bayouos/calamares/bayouos-unpack-prepare.sh"]="0:0:755"
  ["/usr/local/share/bayouos/calamares/bayouos-chroot-prepare.sh"]="0:0:755"
  ["/usr/local/share/bayouos/calamares/bayouos-chroot-cleanup.sh"]="0:0:755"
  ["/usr/local/share/bayouos/calamares/bayouos-initcpioall.sh"]="0:0:755"
  ["/usr/local/share/bayouos/calamares/bayouos-etc-mirror.sh"]="0:0:755"
  ["/usr/local/share/bayouos/calamares/bayouos-sddmtheme.sh"]="0:0:755"
  ["/usr/local/share/bayouos/calamares/bayouos-wallet-config.sh"]="0:0:755"
)
