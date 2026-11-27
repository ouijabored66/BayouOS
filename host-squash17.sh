#!/bin/bash
# BayouOS host step: squash14 for build 17 (plasma-keyboard + Claw
# panel-button wiring in the payload).
set -x
SFS=/home/dylanr/bayouos/distro/archlive/airootfs/usr/local/share/bayouos/bayouos-root.sfs
sudo -n mksquashfs /tmp/payload7 "$SFS.new" -comp zstd -Xcompression-level 3 -e proc sys dev run tmp mnt && mv "$SFS.new" "$SFS"
SQ=$?
echo "SQUASH17-EXIT:$SQ SFS:$(stat -c %s "$SFS")"
