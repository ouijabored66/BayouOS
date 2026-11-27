#!/bin/bash
set -x
B=/home/dylanr/bayouos
WORK=$B/distro/work-woven
modprobe nbd max_part=8 || true
qemu-nbd --disconnect /dev/nbd0 2>/dev/null || true
sleep 1
qemu-nbd --connect /dev/nbd0 $WORK/target.qcow2
sleep 2
mkdir -p $WORK/target-mnt
mount /dev/nbd0p1 $WORK/target-mnt
ARCH=$WORK/target-mnt/bedrock/strata/arch
ls $ARCH/root/
# fetch-only runner (replaces the hijack runner at the same path)
cat > $ARCH/root/weave-run.sh <<'RUNEOF'
#!/bin/sh
exec >> /root/weave-fetch.log 2>&1
set -x
for i in $(seq 1 40); do curl -sI http://deb.debian.org/debian >/dev/null && break; sleep 3; done
BUNDLE=$(realpath /etc/ca-certificates/extracted/tls-ca-bundle.pem 2>/dev/null || true)
if [ -n "$BUNDLE" ] && [ -f "$BUNDLE" ]; then chown root:root "$BUNDLE"; chmod 644 "$BUNDLE"; fi
FETCH=/bedrock/share/brl-fetch/distros/debian
if [ -f "$FETCH" ] && ! grep -q 'm0-sh-link' "$FETCH"; then
  awk '
    /setup_ssl "\$\{bootstrap_dir\}"/ && !done {
      print
      print "    # m0-sh-link: sid dash ships no /bin/sh until maintainer scripts run"
      print "    mkdir -p \"\${bootstrap_dir}/bin\""
      print "    if [ -x \"\${bootstrap_dir}/usr/bin/dash\" ]; then ln -sfn dash \"\${bootstrap_dir}/bin/sh\"; elif [ -x \"\${bootstrap_dir}/usr/bin/bash\" ]; then ln -sfn bash \"\${bootstrap_dir}/bin/sh\"; fi"
      done=1
      next
    }
    /chroot "\$\{bootstrap_dir\}" debootstrap/ {
      sub(/ debootstrap/, " /usr/sbin/debootstrap")
    }
    { print }
  ' "$FETCH" > "$FETCH.new" && mv "$FETCH.new" "$FETCH"
fi
export PATH=$PATH:/bedrock/bin
brl fetch -r sid -m http://deb.debian.org/debian -n debian -s -e debian
echo "fetch exit: $?"
[ -d /bedrock/strata/debian ] && echo DEBIAN-OK
echo WEAVE-FETCH-DONE
sync
systemctl poweroff
RUNEOF
chmod +x $ARCH/root/weave-run.sh
# xtool preinstall (owner request 2026-11-27): single static binary
mkdir -p $ARCH/usr/local/bin
cp /home/dylanr/.local/bin/xtool $ARCH/usr/local/bin/xtool
chmod 755 $ARCH/usr/local/bin/xtool
sha256sum $ARCH/usr/local/bin/xtool
sync
umount $WORK/target-mnt
qemu-nbd --disconnect /dev/nbd0
echo WEAVE2FIX-DONE
