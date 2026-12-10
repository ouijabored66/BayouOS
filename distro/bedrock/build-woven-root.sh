#!/bin/bash
# Build the BayouOS install payload: the pre-woven Bedrock root
# (Arch stratum + Debian sid stratum) as a squashfs the installer
# lays down with unpackfs. HOST-SIDE: needs KVM, qemu-system-x86,
# OVMF, sudo (qemu-nbd/loop for stage-2 kernel extraction), python3.
#
#   stage 1: live ISO + blank 80G target disk -> weave-guest-stage1.sh
#            (GPT/btrfs + pacstrap of the profile package set)
#   stage 2: direct-kernel boot of the target disk ->
#            weave-guest-stage2.sh (hijack + `brl fetch debian` sid)
#   stage 3: live ISO + woven disk -> weave-guest-stage3.sh
#            (mksquashfs served over slirp http for host pickup)
#   host: payload -> archlive/airootfs/usr/local/share/bayouos/bayouos-root.sfs
#
# Guest scripts reach the VM over the host-side HTTP dir (slirp
# guest address 10.0.2.2), driven on the serial console by
# drive-stage.py. Logs: $WORK/stageN-console.log.
#
# Usage: distro/bedrock/build-woven-root.sh [workdir]
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
BEDROCK_DIR=$REPO_ROOT/distro/bedrock
WORK=${1:-$REPO_ROOT/distro/work-woven}
ISO=$(ls -t "$REPO_ROOT"/distro/out/bayouos-*.iso | head -1)
BEDROCK_VER=$(awk '/^version:/{print $2}' "$BEDROCK_DIR/BEDROCK_PIN")
BEDROCK_SH=$WORK/bedrock-linux-$BEDROCK_VER-x86_64.sh
TARGET_DISK=$WORK/target.qcow2
PAYLOAD=$REPO_ROOT/distro/archlive/airootfs/usr/local/share/bayouos/bayouos-root.sfs
OVMF_CODE=${OVMF_CODE:-/usr/share/OVMF/OVMF_CODE_4M.fd}
HTTP_PORT=${HTTP_PORT:-8000}

mkdir -p "$WORK"
[ -f "$ISO" ] || { echo "no live ISO in distro/out" >&2; exit 1; }

# Bedrock installer: reuse the M0 copy, verify the pin.
if [ ! -f "$BEDROCK_SH" ]; then
  cp "$REPO_ROOT/m0/bedrock-linux-$BEDROCK_VER-x86_64.sh" "$BEDROCK_SH"
fi
echo "$(grep sha256 "$BEDROCK_DIR/BEDROCK_PIN" | awk '{print $2}')  $BEDROCK_SH" | sha256sum -c -

[ -f "$TARGET_DISK" ] || qemu-img create -f qcow2 "$TARGET_DISK" 80G

# Serve guest scripts + installer to the VM over slirp.
mkdir -p "$WORK/serve"
cp "$BEDROCK_DIR"/weave-guest-stage*.sh "$WORK/serve/"
cp "$BEDROCK_DIR/hijack-and-fetch.sh" "$WORK/serve/"
cp "$BEDROCK_SH" "$WORK/serve/"
cp "$BEDROCK_DIR/BEDROCK_PIN" "$WORK/serve/" 2>/dev/null || true
( cd "$WORK/serve" && python3 -m http.server "$HTTP_PORT" --bind 127.0.0.1 >/dev/null 2>&1 & echo $! > "$WORK/http.pid" )
trap 'kill $(cat "$WORK/http.pid") 2>/dev/null || true' EXIT
echo "serving $WORK/serve on 127.0.0.1:$HTTP_PORT"

QEMU="qemu-system-x86_64 -accel kvm -cpu host -machine q35 -m 8192 -smp 4 -no-reboot -display none"
NET="-nic user,model=virtio-net-pci"

boot_live_with_disk() { # serial-port disk-args
  local port=$1; shift
  # shellcheck disable=SC2086
  $QEMU $NET "$@" \
    -drive file="$ISO",media=cdrom,readonly=on \
    -drive file="$OVMF_CODE",if=pflash,format=raw,readonly=on \
    -drive file="$WORK/OVMF_VARS.fd",if=pflash,format=raw \
    -serial "tcp:127.0.0.1:$port,server,nowait" &
  echo $!
}

rm -f "$WORK/OVMF_VARS.fd"
cp /usr/share/OVMF/OVMF_VARS_4M.fd "$WORK/OVMF_VARS.fd"

# ---------- stage 1: pacstrap the target tree ----------
S1_PORT=4411
boot_live_with_disk $S1_PORT -drive file="$TARGET_DISK",if=virtio,format=qcow2
S1_PID=$!
cat > "$WORK/stage1.cmds" <<CMDS
curl -s http://10.0.2.2:$HTTP_PORT/weave-guest-stage1.sh -o /root/stage1.sh
curl -s http://10.0.2.2:$HTTP_PORT/weave-guest-stage2.sh -o /root/weave-guest-stage2.sh
curl -s http://10.0.2.2:$HTTP_PORT/hijack-and-fetch.sh -o /root/hijack-and-fetch.sh
curl -s http://10.0.2.2:$HTTP_PORT/$(basename $BEDROCK_SH) -o /root/$(basename $BEDROCK_SH)
BEDROCK_SH=/root/$(basename "$BEDROCK_SH") sh /root/stage1.sh
poweroff
CMDS
sleep 5
python3 "$BEDROCK_DIR/drive-stage.py" $S1_PORT "$WORK/stage1.cmds" WEAVE-STAGE1-DONE 3600 \
  | tee "$WORK/stage1-console.log"
wait $S1_PID

# ---------- stage 2: boot the target disk, hijack + fetch ----------
echo "extracting target kernel+initramfs (needs sudo)..."
mkdir -p "$WORK/mnt"
sudo modprobe nbd max_part=8
sudo qemu-nbd --connect /dev/nbd0 "$TARGET_DISK"
sleep 2
sudo mount -o ro /dev/nbd0p1 "$WORK/mnt" 2>/dev/null || sudo mount -o ro /dev/nbd0 "$WORK/mnt"
cp "$WORK/mnt/boot/vmlinuz-linux" "$WORK/vmlinuz-target"
cp "$WORK/mnt/boot/initramfs-linux.img" "$WORK/initramfs-target"
sudo umount "$WORK/mnt"
sudo qemu-nbd --disconnect /dev/nbd0
S2_PORT=4412
# shellcheck disable=SC2086
$QEMU $NET -kernel "$WORK/vmlinuz-target" -initrd "$WORK/initramfs-target" \
  -append "root=/dev/vda1 rw console=ttyS0,115200 console=tty0" \
  -drive file="$TARGET_DISK",if=virtio,format=qcow2 \
  -serial "tcp:127.0.0.1:$S2_PORT,server,nowait" &
S2_PID=$!
cat > "$WORK/stage2.cmds" <<CMDS
if [ ! -f /root/weave-guest-stage2.sh ]; then curl -s http://10.0.2.2:$HTTP_PORT/weave-guest-stage2.sh -o /root/weave-guest-stage2.sh; fi
sh /root/weave-guest-stage2.sh
poweroff
CMDS
sleep 5
python3 "$BEDROCK_DIR/drive-stage.py" $S2_PORT "$WORK/stage2.cmds" WEAVE-STAGE2-DONE 3600 \
  | tee "$WORK/stage2-console.log"
wait $S2_PID

# ---------- stage 3: squash + http pickup ----------
S3_PORT=4413
boot_live_with_disk $S3_PORT -drive file="$TARGET_DISK",if=virtio,format=qcow2 \
  -nic "user,model=virtio-net-pci,hostfwd=tcp::8123-:8123"
S3_PID=$!
cat > "$WORK/stage3.cmds" <<CMDS
curl -s http://10.0.2.2:$HTTP_PORT/weave-guest-stage3.sh -o /root/stage3.sh
TARGET_DISK=/dev/vda SERVE_PORT=8123 sh /root/stage3.sh
CMDS
sleep 5
python3 "$BEDROCK_DIR/drive-stage.py" $S3_PORT "$WORK/stage3.cmds" WEAVE-STAGE3-SERVE-READY 3600 \
  | tee "$WORK/stage3-console.log" &
DRIVE_PID=$!
sleep 5
for i in $(seq 1 60); do
  if curl -sf "http://127.0.0.1:8123/bayouos-root.sfs" -o "$PAYLOAD.part"; then
    mv "$PAYLOAD.part" "$PAYLOAD"
    break
  fi
  if [ "$i" -eq 60 ]; then
    echo "payload pickup failed" >&2
    kill "$DRIVE_PID" "$S3_PID" 2>/dev/null || true
    exit 1
  fi
  sleep 30
done
ls -la "$PAYLOAD"
# Payload is on the host; the stage-3 VM (still serving) is no longer
# needed. The target disk was synced before serve started; kill qemu.
kill $DRIVE_PID 2>/dev/null || true
kill $S3_PID 2>/dev/null || true
wait $S3_PID 2>/dev/null || true
echo "payload ready: $PAYLOAD"
