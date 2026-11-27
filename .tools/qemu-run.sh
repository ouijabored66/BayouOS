#!/bin/bash
# Userland QEMU wrapper: sets lib + firmware paths for sandbox use.
export LD_LIBRARY_PATH=~/bayouos/.tools/root/usr/lib/x86_64-linux-gnu:$LD_LIBRARY_PATH
exec ~/bayouos/.tools/root/usr/bin/qemu-system-x86_64 -L ~/bayouos/.tools/root/usr/share/qemu "$@"
