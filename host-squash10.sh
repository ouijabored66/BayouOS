#!/bin/bash
set -e
SFS=/home/dylanr/bayouos/distro/archlive/airootfs/usr/local/share/bayouos/bayouos-root.sfs
mksquashfs /tmp/payload7 "$SFS.new" -comp zstd -Xcompression-level 3 -e proc sys dev run tmp mnt
mv "$SFS.new" "$SFS"
echo "SQUASH10-DONE $(stat -c %s "$SFS")" >> /home/dylanr/bayouos/host-steps.log
