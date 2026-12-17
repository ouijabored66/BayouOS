#!/bin/bash
# BayouOS sign-in test suite. Run as ROOT in a throwaway Arch chroot
# (creates users pintest1/pintest2 and /opt/bayoutest):
#   bash tests/run-tests.sh [srcdir]
# Covers: helper (test-prefix build), real PAM stacks via
# pam_start_confdir, bayouos-signin-apply on stock Arch files, shell
# syntax, and the unix_chkpwd setuid regression.
set -u
SRC=$(cd "${1:-$(dirname "$0")/..}" && pwd)
T=/opt/bayoutest
PASS=0 FAIL=0
ok()   { PASS=$((PASS + 1)); echo "PASS: $*"; }
bad()  { FAIL=$((FAIL + 1)); echo "FAIL: $*"; }
check() { local d=$1; shift; if "$@"; then ok "$d"; else bad "$d"; fi; }

[ "$(id -u)" = 0 ] || { echo "run as root" >&2; exit 2; }
rm -rf "$T"
mkdir -p "$T/bin" "$T/lib" "$T/var/lib" "$T/etc/pam.d" "$T/usr/lib/pam.d" "$T/pamconf"
chmod 755 "$T" "$T/bin" "$T/lib"

for u in pintest1 pintest2; do
  id "$u" >/dev/null 2>&1 || useradd -m -s /bin/bash "$u"
done
echo 'pintest1:Correct-Horse-9' | chpasswd
U1=$(id -u pintest1) U2=$(id -u pintest2)

CF="-Wall -Wextra -Werror -O2 -D_FORTIFY_SOURCE=2 -fstack-protector-strong"
TD="-DBAYOUOS_TEST_PREFIX=\"$T\" -DBAYOUOS_LOCK_SECONDS=3 -DBAYOUOS_FAIL_DELAY_MS=50"
H=$T/bin/chk
gcc $CF $TD -fPIE -pie -o "$H" "$SRC/bayouos-pin-chkpwd.c" "$SRC/pinhash.c" -Wl,-z,relro,-z,now -lcrypt -lcrypto \
  && gcc $CF $TD -DBAYOUOS_HELPER_PATH=\"$H\" -fPIC -shared -o "$T/lib/pam_bayouos_wallet.so" \
       "$SRC/pam_bayouos_wallet.c" "$SRC/pinhash.c" -lpam -lcrypt \
  && gcc $CF -fPIC -shared -o "$T/lib/pam_stub.so" "$SRC/tests/pam_stub.c" -lpam \
  && gcc $CF -o "$T/bin/pamtest" "$SRC/tests/pamtest.c" -lpam \
  && ok "test builds compile with -Wall -Wextra -Werror" || { bad "test build"; exit 1; }
chown root:root "$H"; chmod 4755 "$H"

state() { cat "$T/var/lib/bayouos-pin/$U1" 2>/dev/null || echo "none"; }
verify() { printf '%s\0' "$2" | env PAM_USER="$1" "$H"; }
as_user() { local u=$1; shift; su -s /bin/sh "$u" -c "$*"; }

echo "== helper"
check "--set stores PIN" sh -c "printf '2580\n' | $H --set pintest1"
check "pin dir 0700 root" test "$(stat -c %a:%u "$T/etc/bayouos/pin")" = 700:0
check "pin file 0600 root" test "$(stat -c %a:%u "$T/etc/bayouos/pin/pintest1")" = 600:0
check "hash is yescrypt" grep -q '^\$y\$' "$T/etc/bayouos/pin/pintest1"
check "PIN not stored in clear" sh -c "! grep -q 2580 $T/etc/bayouos/pin/pintest1"
check "--set rejects 3 digits" sh -c "! printf '123\n' | $H --set pintest1 2>/dev/null"
check "--set rejects 13 digits" sh -c "! printf '1234567890123\n' | $H --set pintest1 2>/dev/null"
check "--set rejects root" sh -c "! printf '2580\n' | $H --set root 2>/dev/null"
check "correct PIN -> 0" verify pintest1 2580
check "wrong PIN -> 1" sh -c "! printf '1111\0' | PAM_USER=pintest1 $H"
check "failure counted (1)" test "$(state | cut -d' ' -f1)" = 1
check "non-digit input -> 1" sh -c "! printf 'Correct-Horse-9\0' | PAM_USER=pintest1 $H"
check "non-digit input not counted" test "$(state | cut -d' ' -f1)" = 1
check "over-long input -> 1" sh -c "! head -c 200 /dev/zero | tr '\0' 5 | PAM_USER=pintest1 $H"
check "over-long input not counted" test "$(state | cut -d' ' -f1)" = 1
check "success resets counter" sh -c "printf '2580\0' | PAM_USER=pintest1 $H && test \"\$(cut -d' ' -f1 $T/var/lib/bayouos-pin/$U1)\" = 0"
check "PAM_USER=root refused" sh -c "! printf '2580\0' | PAM_USER=root $H"
check "PAM_USER missing (root caller) refused" sh -c "! printf '2580\0' | env -u PAM_USER $H"
for i in 1 2 3 4 5; do printf '9999\0' | PAM_USER=pintest1 "$H"; done
check "5 failures -> locked" sh -c "test \"\$(cut -d' ' -f2 $T/var/lib/bayouos-pin/$U1)\" -gt 0"
check "correct PIN rejected while locked" sh -c "! printf '2580\0' | PAM_USER=pintest1 $H"
sleep 4
check "correct PIN accepted after lock expiry" verify pintest1 2580
check "state reset after success" test "$(state)" = "0 0"
check "state dir 0700 root" test "$(stat -c %a:%u "$T/var/lib/bayouos-pin")" = 700:0

f=$T/etc/bayouos/pin/pintest1
cp -p "$f" "$T/saved"
chmod 644 "$f"; check "pin file mode 0644 refused" sh -c "! printf '2580\0' | PAM_USER=pintest1 $H"
chmod 600 "$f"; chown pintest1 "$f"; check "pin file not owned by root refused" sh -c "! printf '2580\0' | PAM_USER=pintest1 $H"
rm -f "$f"; cp -p "$T/saved" "$T/etc/bayouos/real"; ln -s "$T/etc/bayouos/real" "$f"
check "pin file symlink refused" sh -c "! printf '2580\0' | PAM_USER=pintest1 $H"
rm -f "$f"; cp -p "$T/saved" "$f"
chmod 755 "$T/etc/bayouos/pin"; check "pin dir 0755 refused" sh -c "! printf '2580\0' | PAM_USER=pintest1 $H"
chmod 700 "$T/etc/bayouos/pin"
check "restored pin file works" verify pintest1 2580
check "user without PIN -> 1" sh -c "! printf '2580\0' | PAM_USER=pintest2 $H"
mv "$T/var/lib/bayouos-pin" "$T/var/lib/real-state"; ln -s "$T/var/lib/real-state" "$T/var/lib/bayouos-pin"
check "state dir symlink refused" sh -c "! printf '2580\0' | PAM_USER=pintest1 $H"
rm "$T/var/lib/bayouos-pin"; mv "$T/var/lib/real-state" "$T/var/lib/bayouos-pin"
check "--clear removes PIN" sh -c "$H --clear pintest1 && test ! -e $f && ! printf '2580\0' | PAM_USER=pintest1 $H"
printf '2580\n' | "$H" --set pintest1
printf '7391\n' | "$H" --set pintest2

check "wallet secret needs key" sh -c "! $H --wallet-secret pintest1 2>/dev/null"
check "--init-wallet-key" "$H" --init-wallet-key
check "wallet key 0600 root, 32 bytes" test "$(stat -c %a:%u:%s "$T/etc/bayouos/wallet-master-key")" = 600:0:32
K=$(md5sum < "$T/etc/bayouos/wallet-master-key")
"$H" --init-wallet-key; check "--init-wallet-key keeps existing key" test "$(md5sum < "$T/etc/bayouos/wallet-master-key")" = "$K"
S1=$("$H" --wallet-secret pintest1); S1b=$("$H" --wallet-secret pintest1); S2=$("$H" --wallet-secret pintest2)
S1p=$(PAM_USER=pintest1 "$H" --wallet-secret)
check "wallet secret is 64 hex" sh -c "printf '%s' '$S1' | grep -Eqx '[0-9a-f]{64}'"
check "wallet secret stable" test "$S1" = "$S1b"
check "wallet secret via PAM_USER same" test "$S1" = "$S1p"
check "wallet secret differs per uid" test "$S1" != "$S2"
EXP=$(printf 'bayouos-kwallet:%s' "$U1" | openssl dgst -sha256 -mac HMAC -macopt hexkey:"$(od -An -tx1 "$T/etc/bayouos/wallet-master-key" | tr -d ' \n')" | awk '{print $NF}')
check "wallet secret = HMAC-SHA256(key, bayouos-kwallet:uid)" test "$S1" = "$EXP"
check "wallet secret refused for root" sh -c "! $H --wallet-secret root 2>/dev/null"

echo "== helper as non-root (real setuid binary)"
check "user: own PIN -> 0" as_user pintest1 "printf '2580\0' | $H"
check "user: own PIN with own PAM_USER -> 0" as_user pintest1 "printf '2580\0' | PAM_USER=pintest1 $H"
check "user: other user's PIN via PAM_USER refused" as_user pintest1 "! printf '7391\0' | PAM_USER=pintest2 $H"
check "user: --set refused" as_user pintest1 "! printf '1357\n' | $H --set pintest1 2>/dev/null"
check "user: --clear refused" as_user pintest1 "! $H --clear pintest1 2>/dev/null"
check "user: --init-wallet-key refused" as_user pintest1 "! $H --init-wallet-key 2>/dev/null"
check "user: own wallet secret matches root's" test "$(as_user pintest1 "$H --wallet-secret")" = "$S1"
check "user: other user's wallet secret refused" as_user pintest1 "! $H --wallet-secret pintest2 2>/dev/null"
check "user: other user via PAM_USER ignored" test "$(as_user pintest1 "PAM_USER=pintest2 $H --wallet-secret")" = "$S1"
check "user: cannot read pin dir" as_user pintest1 "! cat $T/etc/bayouos/pin/pintest1 2>/dev/null"
for i in 1 2 3 4 5; do as_user pintest1 "printf '0001\0' | $H"; done
check "user: 5 failures lock (setuid path)" as_user pintest1 "! printf '2580\0' | $H"
check "user: lock state root-owned" test "$(stat -c %u "$T/var/lib/bayouos-pin/$U1")" = 0
as_user pintest1 "rm -f $T/var/lib/bayouos-pin/$U1" 2>/dev/null
check "user: cannot reset own lock" test -e "$T/var/lib/bayouos-pin/$U1"
sleep 4; verify pintest1 2580 >/dev/null
check "helper never echoes the PIN" sh -c "! (printf '2580\0' | PAM_USER=pintest1 $H; printf '1111\0' | PAM_USER=pintest1 $H) 2>&1 | grep -q 2580"

echo "== bayouos-signin-apply"
A=$SRC/bayouos-signin-apply
E=$T/etc
cp "$SRC/tests/stock-pam/etc/lightdm" "$SRC/tests/stock-pam/etc/sudo" "$E/pam.d/"
cp "$SRC/tests/stock-pam/vendor/kde" "$SRC/tests/stock-pam/vendor/polkit-1" "$T/usr/lib/pam.d/"
cp "$SRC/tests/stock-pam/vendor/kde" "$T/usr/lib/pam.d/xfce4-screensaver"
cp "$SRC/tests/stock-pam/etc/sddm" "$E/pam.d/sddm"
# Snapshot of the live service files (backups excluded).
snap() { (cd "$E/pam.d" && for x in *; do case $x in *.bayouos-orig) continue ;; esac; echo "### $x"; cat "$x"; done) > "$1"; }
setmode() { echo "$1" > "$E/bayouos/signin-mode"; sh "$A" "$E" >/dev/null 2>"$T/apply.err"; }
marks() { grep -c '# bayouos-signin$' "$E/pam.d/$1" 2>/dev/null || true; }
snap "$T/s.stock"

setmode password; snap "$T/s.pw1"
check "password: lightdm unchanged except none needed (stock has kwallet session)" test "$(marks lightdm)" = 0
check "password: no kde/polkit copies" test ! -e "$E/pam.d/kde" -a ! -e "$E/pam.d/polkit-1"
check "password: sudo untouched" cmp -s "$E/pam.d/sudo" "$SRC/tests/stock-pam/etc/sudo"
setmode pin; snap "$T/s.pin1"
check "pin: lightdm has 5 marked lines" test "$(marks lightdm)" = 5
check "pin: existing sddm still supported" test "$(marks sddm)" = 5
check "pin: XFCE lock screen" test "$(marks xfce4-screensaver)" = 1
check "pin: kde copied from vendor + 1 line" test "$(marks kde)" = 1 -a -e "$E/pam.d/kde.bayouos-created"
check "pin: sudo 1 line" test "$(marks sudo)" = 1
check "pin: polkit-1 1 line" test "$(marks polkit-1)" = 1
check "pin: lightdm backup made" cmp -s "$E/pam.d/lightdm.bayouos-orig" "$SRC/tests/stock-pam/etc/lightdm"
check "pin: sudo backup made" cmp -s "$E/pam.d/sudo.bayouos-orig" "$SRC/tests/stock-pam/etc/sudo"
check "pin: PIN block is first auth line" sh -c "grep -m1 -E '^-?auth' $E/pam.d/lightdm | grep -q 'default=3'"
check "pin: wallet line directly before stock kwallet auth line" sh -c "grep -B1 -E '^-auth +optional +pam_kwallet5.so\$' $E/pam.d/lightdm | head -1 | grep -q pam_bayouos_wallet"
check "pin: pam_unix path still present (include system-login)" grep -q '^auth .*include .*system-login' "$E/pam.d/lightdm"
sh "$A" "$E" >/dev/null; snap "$T/s.pin2"
check "pin: rerun is idempotent" cmp -s "$T/s.pin1" "$T/s.pin2"
setmode both; snap "$T/s.both1"
check "both: lightdm 5 lines" test "$(marks lightdm)" = 5
check "both: XFCE lock screen" test "$(marks xfce4-screensaver)" = 1
check "both: kde 1 line" test "$(marks kde)" = 1
check "both: sudo back to stock" cmp -s "$E/pam.d/sudo" "$SRC/tests/stock-pam/etc/sudo"
check "both: polkit-1 copy removed" test ! -e "$E/pam.d/polkit-1" -a ! -e "$E/pam.d/polkit-1.bayouos-created"
sh "$A" "$E" >/dev/null; snap "$T/s.both2"
check "both: rerun is idempotent" cmp -s "$T/s.both1" "$T/s.both2"
setmode pin; snap "$T/s.pin3"
check "both -> pin equals first pin" cmp -s "$T/s.pin1" "$T/s.pin3"
setmode password; snap "$T/s.pw2"
check "pin -> password equals first password run" cmp -s "$T/s.pw1" "$T/s.pw2"
check "password again: lightdm back to stock" cmp -s "$E/pam.d/lightdm" "$SRC/tests/stock-pam/etc/lightdm"
check "backups made only once" test "$(ls "$E/pam.d" | grep -c bayouos-orig)" = 3
# lightdm without kwallet lines: auth + session lines get added.
grep -v kwallet5 "$SRC/tests/stock-pam/etc/lightdm" > "$E/pam.d/lightdm"
setmode password
check "password: missing kwallet session line added" sh -c "grep -q '^-session .*pam_kwallet5.so .*auto_start .*# bayouos-signin\$' $E/pam.d/lightdm"
setmode pin
check "pin: missing kwallet auth created after last auth line" sh -c "grep -A1 'pam_bayouos_wallet.so  # bayouos-signin' $E/pam.d/lightdm | tail -1 | grep -q '^-auth .*pam_kwallet5'"
cp "$SRC/tests/stock-pam/etc/lightdm" "$E/pam.d/lightdm"; rm -f "$E/pam.d/lightdm.bayouos-orig"
# Absent desktop services must stay absent.
mkdir -p "$T/e2/etc/pam.d" "$T/e2/etc/bayouos"; echo both > "$T/e2/etc/bayouos/signin-mode"
sh "$A" "$T/e2/etc" >/dev/null 2>"$T/e2.err"
for svc in lightdm sddm kde; do
  check "missing $svc stays absent" test ! -e "$T/e2/etc/pam.d/$svc"
done
echo pin > "$T/e2/etc/bayouos/signin-mode"; sh "$A" "$T/e2/etc" >/dev/null 2>"$T/e2.err"
check "missing sudo/polkit-1 without vendor: warning, not created" sh -c "grep -q 'sudo missing' $T/e2.err && test ! -e $T/e2/etc/pam.d/sudo"
# unix_chkpwd regression
mkdir -p "$T/e2/usr/bin" "$T/e2/usr/lib/bayouos"; : > "$T/e2/usr/bin/unix_chkpwd"; : > "$T/e2/usr/lib/bayouos/bayouos-pin-chkpwd"
chown pintest1 "$T/e2/usr/bin/unix_chkpwd"; chmod 755 "$T/e2/usr/bin/unix_chkpwd"
sh "$A" "$T/e2/etc" >/dev/null 2>&1
check "unix_chkpwd untouched without 'root' arg" test "$(stat -c %a:%U "$T/e2/usr/bin/unix_chkpwd")" = 755:pintest1
sh "$A" "$T/e2/etc" root >/dev/null 2>&1
check "unix_chkpwd root:root 4755 with 'root' arg" test "$(stat -c %a:%U:%G "$T/e2/usr/bin/unix_chkpwd")" = 4755:root:root
check "PIN helper root:root 4755 with 'root' arg" test "$(stat -c %a:%U "$T/e2/usr/lib/bayouos/bayouos-pin-chkpwd")" = 4755:root
check "chroot's real unix_chkpwd is setuid root" sh -c "test -u /usr/bin/unix_chkpwd && test \"\$(stat -c %U /usr/bin/unix_chkpwd)\" = root"

echo "== PAM stacks (pam_start_confdir, real pam_unix/pam_exec)"
P=$T/pamconf
mkpamconf() {
  rm -f "$P"/*
  for x in system-login system-auth system-local-login; do cp "/etc/pam.d/$x" "$P/"; done
  for x in lightdm kde sudo polkit-1; do
    src=$E/pam.d/$x; [ -f "$src" ] || src=$T/usr/lib/pam.d/$x
    sed -e "s#pam_kwallet5.so#$T/lib/pam_stub.so $T/kw.log#" \
        -e "s#pam_bayouos_wallet.so#$T/lib/pam_bayouos_wallet.so#" \
        -e "s#/usr/lib/bayouos/bayouos-pin-chkpwd#$H#" "$src" > "$P/$x"
  done
}
auth() { faillock --user pintest1 --reset 2>/dev/null; rm -f "$T/kw.log"; "$T/bin/pamtest" "$P" "$1" pintest1 "$2"; }
kwlog() { cat "$T/kw.log" 2>/dev/null; }
rm -f /run/faillock/pintest1 2>/dev/null; faillock --user pintest1 --reset 2>/dev/null
"$H" --clear pintest1; printf '2580\n' | "$H" --set pintest1

setmode pin; mkpamconf
check "lightdm/pin: PIN -> success" auth lightdm 2580
check "lightdm/pin: kwallet saw the wallet secret (once)" test "$(kwlog)" = "$S1"
check "lightdm/pin: wrong PIN -> failure" sh -c "! $T/bin/pamtest $P lightdm pintest1 1111"
check "lightdm/pin: password -> success" auth lightdm Correct-Horse-9
check "lightdm/pin: password path gave kwallet the wallet secret" test "$(kwlog)" = "$S1"
check "lightdm/pin: wrong password -> failure" sh -c "! $T/bin/pamtest $P lightdm pintest1 Wrong-Horse-1"
check "kde/pin: PIN -> success" auth kde 2580
check "kde/pin: password -> success" auth kde Correct-Horse-9
check "kde/pin: wrong PIN -> failure" sh -c "! $T/bin/pamtest $P kde pintest1 4444"
check "sudo/pin: PIN -> success" auth sudo 2580
check "polkit-1/pin: PIN -> success" auth polkit-1 2580
check "sudo/pin: password -> success" auth sudo Correct-Horse-9
for i in 1 2 3 4 5; do "$T/bin/pamtest" "$P" kde pintest1 0007; done
check "locked: PIN rejected at lightdm" sh -c "! $T/bin/pamtest $P lightdm pintest1 2580"
check "locked: password still works at lightdm" auth lightdm Correct-Horse-9
check "locked: password still works at sudo" auth sudo Correct-Horse-9
sleep 4; faillock --user pintest1 --reset 2>/dev/null

setmode both; mkpamconf
check "lightdm/both: PIN -> success" auth lightdm 2580
check "kde/both: PIN -> success" auth kde 2580
check "sudo/both: PIN -> failure" sh -c "! $T/bin/pamtest $P sudo pintest1 2580"
check "polkit-1/both: PIN -> failure" sh -c "! $T/bin/pamtest $P polkit-1 pintest1 2580"
check "sudo/both: password -> success" auth sudo Correct-Horse-9
faillock --user pintest1 --reset 2>/dev/null

setmode password; mkpamconf
check "lightdm/password: PIN -> failure" sh -c "! $T/bin/pamtest $P lightdm pintest1 2580"
check "lightdm/password: password -> success" auth lightdm Correct-Horse-9
check "lightdm/password: kwallet gets the password itself" test "$(kwlog)" = Correct-Horse-9
check "kde/password: PIN -> failure" sh -c "! $T/bin/pamtest $P kde pintest1 2580"
faillock --user pintest1 --reset 2>/dev/null

echo "== shell syntax"
for s in "$SRC/bayouos-signin-apply" "$SRC"/../../archlive/airootfs/usr/local/share/bayouos/calamares/bayouos-wallet-config.sh; do
  [ -f "$s" ] || continue
  check "sh -n $(basename "$s")" sh -n "$s"
  check "bash -n $(basename "$s")" bash -n "$s"
done
check "bash -n run-tests.sh" bash -n "$SRC/tests/run-tests.sh"

echo "== RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
