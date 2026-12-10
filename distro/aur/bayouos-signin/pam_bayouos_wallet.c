/* pam_bayouos_wallet: auth-only. In signin-mode pin|both, replace
 * PAM_AUTHTOK with the machine-derived KWallet secret from
 * "bayouos-pin-chkpwd --wallet-secret <user>", so a following
 * pam_kwallet5 always unlocks the wallet with the same key whether the
 * user typed the PIN or the password. Always returns PAM_IGNORE. */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <sys/wait.h>
#include <syslog.h>
#include <unistd.h>

#define PAM_SM_AUTH
#include <security/pam_modules.h>
#include <security/pam_ext.h>

#include "pinhash.h"

#ifndef BAYOUOS_TEST_PREFIX
#define BAYOUOS_TEST_PREFIX ""
#endif
#ifndef BAYOUOS_HELPER_PATH
#define BAYOUOS_HELPER_PATH "/usr/lib/bayouos/bayouos-pin-chkpwd"
#endif
#define MODE_FILE BAYOUOS_TEST_PREFIX "/etc/bayouos/signin-mode"
#define SECRET_HEX 64

static int pin_mode_active(void)
{
    char buf[32] = {0};
    FILE *f = fopen(MODE_FILE, "re");
    if (!f)
        return 0;
    if (!fgets(buf, sizeof buf, f))
        buf[0] = '\0';
    fclose(f);
    buf[strcspn(buf, " \t\r\n")] = '\0';
    return strcmp(buf, "pin") == 0 || strcmp(buf, "both") == 0;
}

static int fetch_secret(const char *user, char *out /* SECRET_HEX + 2 */)
{
    char *const envp[] = {"PATH=/usr/bin", NULL};
    int p[2], status = 0, i;
    size_t n = 0;
    pid_t pid, w;

    if (pipe2(p, O_CLOEXEC) != 0)
        return -1;
    pid = fork();
    if (pid < 0) {
        close(p[0]);
        close(p[1]);
        return -1;
    }
    if (pid == 0) {
        char *const argv[] = {(char *)BAYOUOS_HELPER_PATH, (char *)"--wallet-secret",
                              (char *)user, NULL};
        int nul = open("/dev/null", O_RDWR);
        if (nul < 0 || dup2(nul, 0) < 0 || dup2(p[1], 1) < 0 || dup2(nul, 2) < 0)
            _exit(127);
        execve(BAYOUOS_HELPER_PATH, argv, envp);
        _exit(127);
    }
    close(p[1]);
    while (n < SECRET_HEX + 2) {
        ssize_t r = read(p[0], out + n, SECRET_HEX + 2 - n);
        if (r < 0 && errno == EINTR)
            continue;
        if (r <= 0)
            break;
        n += (size_t)r;
    }
    close(p[0]);
    do
        w = waitpid(pid, &status, 0);
    while (w < 0 && errno == EINTR);
    /* The host app may reap children itself (ECHILD); then rely on output. */
    if (w == pid && !(WIFEXITED(status) && WEXITSTATUS(status) == 0))
        return -1;
    if (n != SECRET_HEX + 1 || out[SECRET_HEX] != '\n')
        return -1;
    for (i = 0; i < SECRET_HEX; i++) {
        char c = out[i];
        if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')))
            return -1;
    }
    out[SECRET_HEX] = '\0';
    return 0;
}

PAM_EXTERN int pam_sm_authenticate(pam_handle_t *pamh, int flags, int argc, const char **argv)
{
    char secret[SECRET_HEX + 2];
    const void *item = NULL;
    (void)flags;
    (void)argc;
    (void)argv;

    if (!pin_mode_active())
        return PAM_IGNORE;
    if (pam_get_item(pamh, PAM_USER, &item) != PAM_SUCCESS || !item ||
        !bayou_user_valid((const char *)item))
        return PAM_IGNORE;
    if (fetch_secret((const char *)item, secret) == 0) {
        if (pam_set_item(pamh, PAM_AUTHTOK, secret) != PAM_SUCCESS)
            pam_syslog(pamh, LOG_ERR, "cannot set wallet authtok");
    } else {
        pam_syslog(pamh, LOG_ERR, "wallet secret unavailable");
    }
    explicit_bzero(secret, sizeof secret);
    return PAM_IGNORE;
}

PAM_EXTERN int pam_sm_setcred(pam_handle_t *pamh, int flags, int argc, const char **argv)
{
    (void)pamh;
    (void)flags;
    (void)argc;
    (void)argv;
    return PAM_IGNORE;
}

PAM_EXTERN int pam_sm_acct_mgmt(pam_handle_t *pamh, int flags, int argc, const char **argv)
{
    (void)pamh;
    (void)flags;
    (void)argc;
    (void)argv;
    return PAM_IGNORE;
}
