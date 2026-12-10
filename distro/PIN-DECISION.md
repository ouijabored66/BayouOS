# PIN sign-in — decision point for ouijabored66 (spec §7.3)

RESOLVED 2026-11-27 by the owner: option (a) — password-only for M2; the sound design below is approved for a later milestone (M5).

UPDATE 2026-12-09: implemented as the bayouos-signin package
(distro/aur/bayouos-signin, see its README.md): Password / PIN /
Password-and-PIN modes, 4–12 digit PIN, own setuid hash checker with
5-try / 300 s lockout (password fallback always works), installer
page `bayousignin`.

Spec §7.3 asks for an optional 4–6 digit PIN, set at install time,
accepted for SDDM login, lock screen, **and sudo/admin** (master
credential), with **mandatory** attempt rate-limiting on every PIN
path. M2 ships the password path only. No PIN code ships. Rationale:

1. Calamares' `users` module has no PIN field. A PIN would need a
   custom viewmodule (new Qt code) plus a target-side credential
   store — untestable in the M2 headless sandbox, and new
   security-critical code written blind is exactly what the spec
   forbids ("If the PIN-as-master-credential cannot be implemented
   soundly ... do NOT ship a weak PIN path").
2. A short numeric PIN is brute-forceable. Soundness needs, on each
   of the login, lock, and sudo paths: a separate PIN hash (never
   the login password hash), and attempt rate-limiting with backoff
   + temporary PIN lockout requiring the password (spec-mandated).
   On Arch that means a dedicated PAM stack (e.g. a `bayouos-pin`
   service file using `pam_faillock` preauth + a hash-check module
   against a root-only PIN db), wired into sddm, login/lock, and
   sudo — then proven with a brute-force probe. None of that is
   done, so shipping a PIN-looking field would be theater.

Proposed sound design (for approval, M5 or later — pairs naturally
with the Claw on-screen-keyboard work):

- Install-time: optional PIN entry (custom Calamares page or a
  first-boot `bayouos-pin-setup`), stored as argon2id hash in a
  root-only db, never in /etc/shadow.
- Auth: a `bayouos-pin` PAM service (`pam_faillock` deny=5
  unlock_time=300 + hash check), included from the sddm, login,
  and sudo stacks *as an alternative sufficient path*.
- Rate-limiting is mandatory and tested: scripted wrong-PIN flood
  against each path must lock the PIN path while the password path
  keeps working.

Options for ouijabored66:

- (a) Password-only stands (current M2); PIN design approved for a
  later milestone.
- (b) PIN dropped from the spec entirely.
- (c) PIN holds M2 (not recommended: blocks the installer on new
  untestable PAM code).
