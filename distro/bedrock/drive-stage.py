#!/usr/bin/env python3
"""Drive one build-VM stage over a TCP serial console.

Usage: drive-stage.py PORT COMMAND_FILE MARKER [TIMEOUT_S]
  Connects to 127.0.0.1:PORT (qemu -serial tcp:..,server,nowait),
  waits for a root shell, sends COMMAND_FILE line by line, then waits
  for MARKER on the console (or qemu exit). Exit 0 iff MARKER seen.
"""
import socket
import sys
import time

port = int(sys.argv[1])
cmdfile = sys.argv[2]
marker = sys.argv[3].encode()
timeout = int(sys.argv[4]) if len(sys.argv) > 4 else 3600

with open(cmdfile) as f:
    cmds = [line.rstrip("\n") for line in f if line.strip() and not line.startswith("#")]

buf = b""
deadline = time.time() + timeout
s = socket.create_connection(("127.0.0.1", port), timeout=30)
s.settimeout(5)
saw_marker = False


def wait_for(needle, what):
    global buf, saw_marker
    needle_b = needle.encode() if isinstance(needle, str) else needle
    while time.time() < deadline:
        try:
            chunk = s.recv(65536)
        except socket.timeout:
            continue
        if not chunk:
            time.sleep(0.5)
            continue
        buf += chunk
        sys.stdout.buffer.write(chunk)
        sys.stdout.buffer.flush()
        if marker in buf:
            saw_marker = True
            return True
        if needle_b in buf:
            return True
    print(f"\nTIMEOUT waiting for {what}\n", flush=True)
    return False


# Live ISO autologs root in on ttyS0 (airootfs serial-getty autologin).
# Sync with a sentinel (re-sent until echoed: early bytes go to the
# firmware/bootloader and are lost while the VM boots).
import random
token = f"DRIVE-SYNC-{random.randint(100000, 999999)}"
s.sendall(b"\n")
synced = False
while time.time() < deadline and not synced:
    s.sendall(f"echo {token}\n".encode())
    end = time.time() + 30
    while time.time() < end:
        try:
            chunk = s.recv(65536)
        except socket.timeout:
            continue
        if not chunk:
            time.sleep(1)
            continue
        buf += chunk
        sys.stdout.buffer.write(chunk)
        sys.stdout.buffer.flush()
        if marker in buf:
            saw_marker = True
            synced = True
            break
        if token.encode() in buf:
            synced = True
            break
if not synced:
    print("\nTIMEOUT waiting for shell sync\n", flush=True)
    sys.exit(1)
time.sleep(1)
for cmd in cmds:
    s.sendall(b"\n")
    time.sleep(0.5)
    s.sendall(cmd.encode() + b"\n")
    time.sleep(1)

while time.time() < deadline and not saw_marker:
    try:
        chunk = s.recv(65536)
    except socket.timeout:
        continue
    if not chunk:
        time.sleep(1)
        continue
    buf += chunk
    sys.stdout.buffer.write(chunk)
    sys.stdout.buffer.flush()

print(f"\nMARKER {'SEEN' if saw_marker else 'MISSING'}: {marker.decode()}\n", flush=True)
sys.exit(0 if saw_marker else 1)
