#!/bin/bash
set -x
B=/home/dylanr/bayouos
WORK=$B/distro/work-woven
R=$B/m0/root.x86_64
cleanup() {
  umount $R/mnt/target 2>/dev/null
  umount $WORK/target-mnt 2>/dev/null
  qemu-nbd --disconnect /dev/nbd0 2>/dev/null
}
fail() { echo "WEAVE1-FAILED: $*"; cleanup; exit 1; }
mkdir -p $WORK
modprobe nbd max_part=8 || true
qemu-nbd --disconnect /dev/nbd0 2>/dev/null || true
sleep 1
qemu-nbd --connect /dev/nbd0 $WORK/target.qcow2 || fail nbd-connect
for i in $(seq 1 15); do [ -b /dev/nbd0 ] && break; sleep 1; done
sgdisk --zap-all /dev/nbd0 || fail sgdisk-zap
sgdisk --new=1:0:0 --typecode=1:8300 --change-name=1:bayouos_root /dev/nbd0 || fail sgdisk-new
partprobe /dev/nbd0 || true
udevadm settle || true
for i in $(seq 1 15); do [ -b /dev/nbd0p1 ] && break; sleep 1; done
[ -b /dev/nbd0p1 ] || fail no-partition-node
mkfs.btrfs -f -L bayouos_root /dev/nbd0p1 || fail mkfs
[ "$(blkid -p -o value -s TYPE /dev/nbd0p1)" = "btrfs" ] || fail not-btrfs
mkdir -p $WORK/target-mnt
mount /dev/nbd0p1 $WORK/target-mnt || fail mount
mountpoint -q $WORK/target-mnt || fail mount-verify
mountpoint -q $R/proc || mount -t proc proc $R/proc
mountpoint -q $R/sys || mount --rbind /sys $R/sys
mountpoint -q $R/dev || mount --rbind /dev $R/dev
mkdir -p $R/mnt/bayouos $R/mnt/target
mountpoint -q $R/mnt/bayouos || mount --bind $B $R/mnt/bayouos
mountpoint -q $R/mnt/target || mount --bind $WORK/target-mnt $R/mnt/target
touch $WORK/target-mnt/.sentinel
[ -f $R/mnt/target/.sentinel ] || fail bind-verify
rm $WORK/target-mnt/.sentinel
cp $B/distro/archlive/pacman.conf $WORK/pacman-weave.conf
cat >> $WORK/pacman-weave.conf <<'CFGEOF'

[bayouos-local]
SigLevel = Never
Server = file:///mnt/bayouos/distro/archlive/custompkgs
CFGEOF
grep -vE '^\s*(#|$)' $B/distro/archlive/packages.x86_64 | grep -oE '^[a-zA-Z0-9._+-]+' > $WORK/pkgs.txt
wc -l $WORK/pkgs.txt
chroot $R pacstrap -C /mnt/bayouos/distro/work-woven/pacman-weave.conf -c /mnt/target $(cat $WORK/pkgs.txt)
rc=$?
echo PACSTRAP-EXIT:$rc
[ $rc -eq 0 ] || fail pacstrap
chroot $R genfstab -U /mnt/target >> $WORK/target-mnt/etc/fstab
chroot $R arch-chroot /mnt/target systemctl enable NetworkManager.service
cp $B/distro/bedrock/hijack-and-fetch.sh $WORK/target-mnt/root/
cp $B/m0/bedrock-linux-0.7.31-x86_64.sh $WORK/target-mnt/root/
cp $B/distro/bedrock/weave-guest-stage2.sh $WORK/target-mnt/root/
cat > $WORK/target-mnt/root/weave-run.sh <<'RUNEOF'
#!/bin/sh
exec >> /root/weave-stage2.log 2>&1
set -x
systemctl is-system-running --wait
for i in $(seq 1 40); do curl -sI http://deb.debian.org/debian >/dev/null && break; sleep 3; done
export PATH=/bedrock/bin:$PATH
sh /root/hijack-and-fetch.sh /root/bedrock-linux-0.7.31-x86_64.sh
echo "hijack-fetch exit: $?"
[ -x /bedrock/bin/brl ] && echo BRL-OK
[ -d /bedrock/strata/debian ] && echo DEBIAN-OK
echo WEAVE-STAGE2-DONE
sync
systemctl poweroff
RUNEOF
chmod +x $WORK/target-mnt/root/weave-run.sh
cat > $WORK/target-mnt/etc/systemd/system/bayouos-weave.service <<'SVCEOF'
[Unit]
Description=BayouOS weave stage 2 (one-shot build step)
After=NetworkManager.service network-online.target
Wants=network-online.target
[Service]
Type=oneshot
ExecStart=/root/weave-run.sh
TimeoutStartSec=1800
[Install]
WantedBy=multi-user.target
SVCEOF
chroot $R arch-chroot /mnt/target systemctl enable bayouos-weave.service
sync
cleanup
echo WEAVE1-DONE
