#!/bin/sh
# Weave Bedrock 0.7.31 into an installed, writable Arch system and
# fetch Debian sid as stratum "debian".
#
# Proven on the M0 disk image (BUILD-LOG.md, 2026-11-27). Do not run
# this against a 9p or squashfs root: the hijack refuses a root it
# cannot write, and a live ISO root is not the installed system.
#
# Usage (as root, on the installed Arch system, before the first
# Bedrock-init boot):
#   sh hijack-and-fetch.sh /path/to/bedrock-linux-0.7.31-x86_64.sh
set -u
INSTALLER=${1:-/root/bedrock-linux-0.7.31-x86_64.sh}

if [ ! -f "$INSTALLER" ]; then
  echo "missing installer: $INSTALLER" >&2
  exit 1
fi

# Bedrock's downloader requires the CA bundle to be root:root mode 644.
BUNDLE=$(realpath /etc/ca-certificates/extracted/tls-ca-bundle.pem 2>/dev/null || true)
if [ -n "$BUNDLE" ] && [ -f "$BUNDLE" ]; then
  chown root:root "$BUNDLE"
  chmod 644 "$BUNDLE"
fi

printf 'Not reversible!\n' | sh "$INSTALLER" --hijack arch

# brl extracts Debian bootstrap debs without maintainer scripts.
# sid dash has /usr/bin/dash and no /bin/sh; debootstrap is #!/bin/sh
# and lives at /usr/sbin/debootstrap. Patch the fetch script once.
FETCH=/bedrock/share/brl-fetch/distros/debian
if [ -f "$FETCH" ] && ! grep -q 'm0-sh-link' "$FETCH"; then
  awk '
    /setup_ssl "\$\{bootstrap_dir\}"/ && !done {
      print
      print "    # m0-sh-link: sid dash ships no /bin/sh until maintainer scripts run"
      print "    mkdir -p \"${bootstrap_dir}/bin\""
      print "    if [ -x \"${bootstrap_dir}/usr/bin/dash\" ]; then ln -sfn dash \"${bootstrap_dir}/bin/sh\"; elif [ -x \"${bootstrap_dir}/usr/bin/bash\" ]; then ln -sfn bash \"${bootstrap_dir}/bin/sh\"; fi"
      done=1
      next
    }
    /chroot "\$\{bootstrap_dir\}" debootstrap/ {
      sub(/ debootstrap/, " /usr/sbin/debootstrap")
    }
    { print }
  ' "$FETCH" > "$FETCH.new" && mv "$FETCH.new" "$FETCH"
fi

# -s / -e: show and enable need Bedrock crossfs (Bedrock init as pid 1).
# Enable debian on the first boot into Bedrock instead.
/bedrock/bin/brl fetch -r sid -m http://deb.debian.org/debian -n debian -s -e debian
