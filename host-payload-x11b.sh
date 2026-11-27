#!/bin/bash
# BayouOS host step: theme package build + payload transaction for the
# X11-default session and the ChromeOS-dark default theme
# (Dylan's decisions, 2026-11-27).
#   1. Build bayouos-theme-chromeos in the build chroot -> custompkgs.
#   2. pacman --root install into the payload stratum:
#      kwin-x11, bayouos-plasma-x11-session, bayouos-theme-chromeos
#      (bayouos-local) + tela-icon-theme, vimix-cursors, kvantum
#      (official repos).
#   3. Verify the stratum contents.
set -x
R=/home/dylanr/bayouos/m0/root.x86_64
P=/tmp/payload7/bedrock/strata/arch
chroot $R id build >/dev/null 2>&1 || chroot $R useradd -m -u 1000 -s /usr/bin/bash build
mountpoint -q $R/proc || mount -t proc proc $R/proc
mountpoint -q $R/sys || mount --rbind /sys $R/sys
mountpoint -q $R/dev || mount --rbind /dev $R/dev
mkdir -p $R/mnt/bayouos $R/mnt/payload7
mountpoint -q $R/mnt/bayouos || mount --bind /home/dylanr/bayouos $R/mnt/bayouos
mountpoint -q $R/mnt/payload7 || mount --bind /tmp/payload7 $R/mnt/payload7
# 1. theme package
chroot $R su build -c "cd /mnt/bayouos/distro/aur/bayouos-theme-chromeos && makepkg -d --noconfirm && mv -f bayouos-theme-chromeos-*.pkg.tar.zst /mnt/bayouos/distro/archlive/custompkgs/"
chroot $R su build -c "cd /mnt/bayouos/distro/archlive/custompkgs && repo-add bayouos-local.db.tar.gz *.pkg.tar.zst"
# 2. payload pacman config: stratum's own + local repo, CheckSpace off
sed 's/^CheckSpace/#CheckSpace/' /tmp/payload7/bedrock/strata/arch/etc/pacman.conf > /tmp/pacman-payload.conf
printf '\n[bayouos-local]\nSigLevel = Never\nServer = file:///mnt/bayouos/distro/archlive/custompkgs\n' >> /tmp/pacman-payload.conf
cp /tmp/pacman-payload.conf $R/tmp/pacman-payload.conf
chroot $R pacman --root /mnt/payload7/bedrock/strata/arch --config /tmp/pacman-payload.conf -Sy --noconfirm kwin-x11 bayouos-plasma-x11-session bayouos-theme-chromeos vimix-cursors kvantum
TX_EXIT=$?
# 3. verify
ls -la $P/usr/bin/kwin_x11 $P/usr/bin/startplasma-x11 $P/usr/share/xsessions/plasmax11.desktop
ls -d $P/usr/share/plasma/look-and-feel/com.github.vinceliuice.ChromeOS-dark $P/usr/share/icons/Tela-dark $P/usr/share/icons/Vimix-cursors $P/usr/share/wallpapers/BayouOS/contents/images
grep -o "Wallpaper/org.kde.image/General" -A0 $P/usr/share/plasma/look-and-feel/com.github.vinceliuice.ChromeOS-dark/contents/layouts/org.kde.plasma.desktop-layout.js | head -1
grep -o "file:///usr/share/wallpapers/BayouOS[^\"]*" $P/usr/share/plasma/look-and-feel/com.github.vinceliuice.ChromeOS-dark/contents/layouts/org.kde.plasma.desktop-layout.js
echo PAYLOADX11-EXIT:$TX_EXIT
