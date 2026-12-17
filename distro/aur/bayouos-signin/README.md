# bayouos-signin

Sign-in modes chosen in the installer's "Sign-in" page (Calamares module
`bayousignin`), stored in `/etc/bayouos/signin-mode`:

| mode       | LightDM login        | lock screen (`xfce4-screensaver`) | sudo / polkit-1  |
|------------|-------------------|---------------------|------------------|
| `password` | password          | password            | password         |
| `pin`      | PIN or password   | PIN or password     | PIN or password  |
| `both`     | PIN or password   | PIN or password     | password only    |

The account password always works as a fallback; `pam_unix` is never removed.

## Files

- `/etc/bayouos/pin/<user>`: yescrypt hash of the PIN (root 0600, dir 0700).
  Set or clear with `bayouos-pin-chkpwd --set <user>` (PIN on stdin) or `--clear <user>`.
- `/var/lib/bayouos-pin/<uid>`: rate-limit state. After 5 wrong PINs in a row
  the PIN is locked for 300 s (even the right PIN is refused), but the password still works.
  Input that is not 4-12 digits (for example a password) is not counted.
- `/etc/bayouos/wallet-master-key`: 32 random bytes (root 0600). In pin/both mode
  `pam_bayouos_wallet.so` sets the KWallet password to HMAC-SHA256(key, "bayouos-kwallet:<uid>"),
  so the wallet opens silently whether the user signed in with the PIN or the password.
  **Trade-off:** the wallet is protected by the machine (root + disk), not by a
  user secret. Root, or anyone holding the unencrypted disk, can open it.
  In password mode KWallet keeps its default behaviour: the wallet key comes from the password.

## Applying / switching modes

    echo pin > /etc/bayouos/signin-mode     # or both / password
    bayouos-pin-chkpwd --init-wallet-key    # pin/both
    bayouos-signin-apply /etc

`bayouos-signin-apply` is idempotent. Every line it adds is marked `# bayouos-signin`,
and it saves each original once as `<file>.bayouos-orig`. On Bedrock, run it on
both etc layers (`/etc` and `/bedrock/strata/arch/etc`). The installer step
`bayouos-wallet-config.sh` does this for you.

## Regression check: unix_chkpwd

The lock screen runs as the user, so `pam_unix` needs `/usr/bin/unix_chkpwd` to be
**root:root 4755**. The same goes for `bayouos-pin-chkpwd`. The Calamares
`bayouos-bedrock-finalize.sh` step enforces unix_chkpwd, and
`bayouos-wallet-config.sh` enforces the PIN helper. `bayouos-signin-apply <etc> root`
enforces both. `tests/run-tests.sh` checks this.

## Tests

As root in a throwaway Arch chroot: `bash tests/run-tests.sh`. The suite builds
test variants (`-DBAYOUOS_TEST_PREFIX`, short lock) under `/opt/bayoutest`, creates
users `pintest1` and `pintest2`, and runs real PAM stacks with `pam_start_confdir()`.
