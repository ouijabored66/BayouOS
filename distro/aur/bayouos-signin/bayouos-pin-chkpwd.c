/* bayouos-pin-chkpwd: BayouOS PIN checker (setuid root, PAM helper).
 *
 * Default:              PIN on stdin (pam_exec expose_authtok, up to NUL/EOF).
 *                       Exit 0 only if it matches /etc/bayouos/pin/<user>.
 * --set <user>          root only: PIN line on stdin, store yescrypt hash.
 * --clear <user>        root only: remove the user's PIN.
 * --init-wallet-key     root only: create /etc/bayouos/wallet-master-key.
 * --wallet-secret [u]   print HMAC-SHA256(master key, "bayouos-kwallet:<uid>")
 *                       as 64 hex chars. Root: any user (arg or PAM_USER);
 *                       otherwise only the caller's own uid.
 *
 * Wallet trade-off (accepted by the owner): the KWallet password in
 * pin/both mode is derived from a root-only machine key, so the wallet
 * is protected by the machine (root + disk), NOT by a user secret.
 * Anyone with root or the unencrypted disk can open it. In exchange,
 * there is never a KWallet password prompt, whichever credential
 * (PIN or password) was used to sign in.
 *
 * Rate limit: 5 consecutive failures lock the PIN for 300 s (password
 * fallback in PAM is unaffected). The failure is recorded BEFORE the
 * hash check so killing the process cannot skip the count.
 * Never prints or logs the PIN or any hash.
 */
#define _GNU_SOURCE
#include "pinhash.h"

#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <openssl/evp.h>
#include <pwd.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <syslog.h>
#include <time.h>
#include <unistd.h>

#ifndef BAYOUOS_TEST_PREFIX
#define BAYOUOS_TEST_PREFIX ""
#endif
#ifndef BAYOUOS_LOCK_SECONDS
#define BAYOUOS_LOCK_SECONDS 300
#endif
#ifndef BAYOUOS_FAIL_DELAY_MS
#define BAYOUOS_FAIL_DELAY_MS 1000
#endif
#define MAX_FAILS 5
#define INPUT_MAX 128

#define ETC_DIR BAYOUOS_TEST_PREFIX "/etc/bayouos"
#define PIN_DIR ETC_DIR "/pin"
#define KEY_FILE ETC_DIR "/wallet-master-key"
#define KEY_LEN 32
#define STATE_DIR BAYOUOS_TEST_PREFIX "/var/lib/bayouos-pin"

static void die_usage(void)
{
    fputs("usage: bayouos-pin-chkpwd [--set USER | --clear USER | "
          "--init-wallet-key | --wallet-secret [USER]]\n", stderr);
    exit(2);
}

static void sanitize(char **pam_user)
{
    struct rlimit rl = {0, 0};
    const char *pu;
    int fd;

    umask(077);
    prctl(PR_SET_DUMPABLE, 0, 0, 0, 0);
    setrlimit(RLIMIT_CORE, &rl);
    signal(SIGPIPE, SIG_IGN);
    for (fd = 0; fd < 3; fd++) {
        if (fcntl(fd, F_GETFD) == -1) {
            int n = open("/dev/null", O_RDWR);
            if (n < 0 || (n != fd && (dup2(n, fd) < 0 || close(n) < 0)))
                _exit(1);
        }
    }
    close_range(3, ~0U, 0);
    /* Trusted as the target only when the real uid is 0; otherwise used
     * solely to refuse a mismatch with the caller. */
    pu = getenv("PAM_USER");
    *pam_user = pu ? strndup(pu, 64) : NULL;
    clearenv();
    setenv("PATH", "/usr/bin", 1);
}

/* Read up to NUL/EOF (or one line if line_mode). Returns length,
 * -1 if too long or on error. buf must hold INPUT_MAX + 1. */
static ssize_t read_secret(char *buf, int line_mode)
{
    size_t n = 0;
    for (;;) {
        char c;
        ssize_t r = read(0, &c, 1);
        if (r < 0 && errno == EINTR)
            continue;
        if (r <= 0 || c == '\0' || (line_mode && c == '\n'))
            break;
        if (n >= INPUT_MAX) {
            explicit_bzero(buf, INPUT_MAX + 1);
            return -1;
        }
        buf[n++] = c;
    }
    if (n > 0 && buf[n - 1] == '\n')
        n--;
    buf[n] = '\0';
    return (ssize_t)n;
}

/* Directory must exist (or be created) as root-owned, no group/other
 * write, not a symlink. */
static int ensure_dir(const char *path, mode_t mode, int create)
{
    struct stat st;
    if (lstat(path, &st) != 0) {
        if (!create || errno != ENOENT || mkdir(path, mode) != 0)
            return -1;
        if (lstat(path, &st) != 0)
            return -1;
    }
    if (!S_ISDIR(st.st_mode) || st.st_uid != 0 || (st.st_mode & 022))
        return -1;
    return 0;
}

/* Open a root-owned regular file with exact mode 0600, no symlinks. */
static int open_secure(const char *path)
{
    struct stat st;
    int fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NOCTTY);
    if (fd < 0)
        return -1;
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_uid != 0 ||
        (st.st_mode & 07777) != 0600) {
        close(fd);
        return -1;
    }
    return fd;
}

static ssize_t read_all(int fd, void *buf, size_t cap)
{
    size_t n = 0;
    while (n < cap) {
        ssize_t r = read(fd, (char *)buf + n, cap - n);
        if (r < 0 && errno == EINTR)
            continue;
        if (r < 0)
            return -1;
        if (r == 0)
            break;
        n += (size_t)r;
    }
    return (ssize_t)n;
}

static int load_hash(const char *user, char *hash, size_t cap)
{
    char path[PATH_MAX];
    struct stat st;
    ssize_t n;
    int fd;

    if (lstat(PIN_DIR, &st) != 0 || !S_ISDIR(st.st_mode) || st.st_uid != 0 ||
        (st.st_mode & 077))
        return -1;
    snprintf(path, sizeof path, "%s/%s", PIN_DIR, user);
    fd = open_secure(path);
    if (fd < 0)
        return -1;
    n = read_all(fd, hash, cap - 1);
    close(fd);
    if (n <= 0)
        return -1;
    hash[n] = '\0';
    hash[strcspn(hash, "\n")] = '\0';
    return hash[0] == '$' ? 0 : -1;
}

/* Rate-limit state: "<failures> <locked_until>\n" in STATE_DIR/<uid>. */
struct rl_state {
    int fd;
    long fails;
    long long until;
};

static int rl_open(uid_t uid, struct rl_state *s)
{
    char path[PATH_MAX], buf[64];
    struct stat st;
    ssize_t n;

    s->fails = 0;
    s->until = 0;
    if (ensure_dir(STATE_DIR, 0700, 1) != 0)
        return -1;
    snprintf(path, sizeof path, "%s/%u", STATE_DIR, (unsigned)uid);
    s->fd = open(path, O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC | O_NOCTTY, 0600);
    if (s->fd < 0)
        return -1;
    if (fstat(s->fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_uid != 0 ||
        flock(s->fd, LOCK_EX) != 0) {
        close(s->fd);
        return -1;
    }
    n = pread(s->fd, buf, sizeof buf - 1, 0);
    if (n > 0) {
        buf[n] = '\0';
        if (sscanf(buf, "%ld %lld", &s->fails, &s->until) != 2 || s->fails < 0) {
            s->fails = 0;
            s->until = 0;
        }
    }
    return 0;
}

static int rl_write(struct rl_state *s)
{
    char buf[64];
    int len = snprintf(buf, sizeof buf, "%ld %lld\n", s->fails, s->until);
    if (ftruncate(s->fd, 0) != 0 || pwrite(s->fd, buf, (size_t)len, 0) != len)
        return -1;
    return fsync(s->fd);
}

static void rl_reset(uid_t uid)
{
    char path[PATH_MAX];
    snprintf(path, sizeof path, "%s/%u", STATE_DIR, (unsigned)uid);
    unlink(path);
}

static void fail_delay(void)
{
    struct timespec ts = {BAYOUOS_FAIL_DELAY_MS / 1000,
                          (BAYOUOS_FAIL_DELAY_MS % 1000) * 1000000L};
    while (nanosleep(&ts, &ts) != 0 && errno == EINTR)
        ;
}

static int do_verify(char *pam_user)
{
    char pin[INPUT_MAX + 1], hash[BAYOU_HASH_MAX];
    struct rl_state s;
    struct passwd *pw;
    long long now;
    ssize_t n;
    int ok;

    n = read_secret(pin, 0);
    if (n < 0 || !bayou_pin_valid(pin)) {
        explicit_bzero(pin, sizeof pin);
        return 1; /* not a PIN (e.g. a password): not counted */
    }
    if (getuid() == 0) {
        if (!pam_user || !bayou_user_valid(pam_user))
            goto out_fail;
        pw = getpwnam(pam_user);
    } else {
        pw = getpwuid(getuid());
        /* Never verify one user's PIN on behalf of another. */
        if (pw && pam_user && strcmp(pam_user, pw->pw_name) != 0)
            goto out_fail;
    }
    if (!pw || pw->pw_uid == 0 || !bayou_user_valid(pw->pw_name))
        goto out_fail;
    if (load_hash(pw->pw_name, hash, sizeof hash) != 0)
        goto out_fail;
    if (rl_open(pw->pw_uid, &s) != 0) {
        syslog(LOG_ERR, "PIN rate-limit state unavailable for uid %u", (unsigned)pw->pw_uid);
        goto out_fail;
    }
    now = (long long)time(NULL);
    if (s.until > now + BAYOUOS_LOCK_SECONDS)
        s.until = now + BAYOUOS_LOCK_SECONDS; /* clock went backwards */
    if (s.until > now) {
        close(s.fd);
        goto out_fail;
    }
    if (s.until != 0) {
        s.fails = 0;
        s.until = 0;
    }
    /* Count pessimistically first; undo on success. */
    s.fails++;
    if (s.fails >= MAX_FAILS)
        s.until = now + BAYOUOS_LOCK_SECONDS;
    if (rl_write(&s) != 0) {
        close(s.fd);
        goto out_fail;
    }
    ok = bayou_pin_verify(pin, hash);
    explicit_bzero(pin, sizeof pin);
    explicit_bzero(hash, sizeof hash);
    if (ok) {
        s.fails = 0;
        s.until = 0;
        rl_write(&s);
        close(s.fd);
        return 0;
    }
    syslog(LOG_NOTICE, "PIN failure for uid %u (%ld/%d)", (unsigned)pw->pw_uid,
           s.fails, MAX_FAILS);
    if (s.until)
        syslog(LOG_WARNING, "PIN locked for uid %u", (unsigned)pw->pw_uid);
    fail_delay(); /* still holding the lock: serializes guesses */
    close(s.fd);
    return 1;
out_fail:
    explicit_bzero(pin, sizeof pin);
    return 1;
}

static struct passwd *root_target(const char *user)
{
    struct passwd *pw;
    if (getuid() != 0) {
        fputs("bayouos-pin-chkpwd: permission denied\n", stderr);
        exit(1);
    }
    if (!bayou_user_valid(user) || !(pw = getpwnam(user)) || pw->pw_uid == 0) {
        fputs("bayouos-pin-chkpwd: invalid user\n", stderr);
        exit(1);
    }
    return pw;
}

static int do_set(const char *user)
{
    struct passwd *pw = root_target(user);
    char pin[INPUT_MAX + 1], hash[BAYOU_HASH_MAX];
    size_t len;
    int rc = 1;

    if (read_secret(pin, 1) < 0 || !bayou_pin_valid(pin)) {
        fputs("bayouos-pin-chkpwd: PIN must be 4-12 digits\n", stderr);
        goto out;
    }
    if (ensure_dir(ETC_DIR, 0755, 1) != 0 || ensure_dir(PIN_DIR, 0700, 1) != 0 ||
        chmod(PIN_DIR, 0700) != 0) {
        fputs("bayouos-pin-chkpwd: unsafe or missing " PIN_DIR "\n", stderr);
        goto out;
    }
    if (bayou_pin_hash(pin, hash, sizeof hash) != 0) {
        fputs("bayouos-pin-chkpwd: hashing failed\n", stderr);
        goto out;
    }
    len = strlen(hash);
    hash[len++] = '\n';
    if (bayou_write_atomic(PIN_DIR, pw->pw_name, hash, len, 0600) != 0) {
        perror("bayouos-pin-chkpwd: write");
        goto out;
    }
    rl_reset(pw->pw_uid);
    rc = 0;
out:
    explicit_bzero(pin, sizeof pin);
    explicit_bzero(hash, sizeof hash);
    return rc;
}

static int do_clear(const char *user)
{
    struct passwd *pw = root_target(user);
    char path[PATH_MAX];
    snprintf(path, sizeof path, "%s/%s", PIN_DIR, pw->pw_name);
    if (unlink(path) != 0 && errno != ENOENT) {
        perror("bayouos-pin-chkpwd: unlink");
        return 1;
    }
    rl_reset(pw->pw_uid);
    return 0;
}

static int load_key(unsigned char key[KEY_LEN])
{
    unsigned char extra;
    int fd = open_secure(KEY_FILE), ok;
    if (fd < 0)
        return -1;
    ok = read_all(fd, key, KEY_LEN) == KEY_LEN && read_all(fd, &extra, 1) == 0;
    close(fd);
    return ok ? 0 : -1;
}

static int do_init_key(void)
{
    unsigned char key[KEY_LEN];
    int rc = 1;
    if (getuid() != 0) {
        fputs("bayouos-pin-chkpwd: permission denied\n", stderr);
        return 1;
    }
    if (load_key(key) == 0) {
        rc = 0;
        goto out;
    }
    if (access(KEY_FILE, F_OK) == 0) {
        fputs("bayouos-pin-chkpwd: " KEY_FILE " exists but is invalid\n", stderr);
        goto out;
    }
    if (ensure_dir(ETC_DIR, 0755, 1) != 0 || bayou_random(key, KEY_LEN) != 0 ||
        bayou_write_atomic(ETC_DIR, "wallet-master-key", key, KEY_LEN, 0600) != 0) {
        fputs("bayouos-pin-chkpwd: cannot create wallet key\n", stderr);
        goto out;
    }
    rc = 0;
out:
    explicit_bzero(key, sizeof key);
    return rc;
}

static int do_wallet_secret(const char *user, const char *pam_user)
{
    unsigned char key[KEY_LEN], mac[EVP_MAX_MD_SIZE];
    char msg[64], hex[2 * 32 + 2];
    struct passwd *pw;
    size_t maclen = 0, i;
    int len, rc;

    if (getuid() == 0) {
        const char *u = user ? user : pam_user;
        if (!u || !bayou_user_valid(u))
            return 1;
        pw = getpwnam(u);
    } else {
        pw = user ? (bayou_user_valid(user) ? getpwnam(user) : NULL) : getpwuid(getuid());
        if (pw && pw->pw_uid != getuid())
            pw = NULL;
    }
    if (!pw || pw->pw_uid == 0) {
        fputs("bayouos-pin-chkpwd: permission denied\n", stderr);
        return 1;
    }
    if (load_key(key) != 0) {
        fputs("bayouos-pin-chkpwd: wallet key unavailable\n", stderr);
        return 1;
    }
    len = snprintf(msg, sizeof msg, "bayouos-kwallet:%u", (unsigned)pw->pw_uid);
    if (!EVP_Q_mac(NULL, "HMAC", NULL, "SHA256", NULL, key, KEY_LEN,
                   (unsigned char *)msg, (size_t)len, mac, sizeof mac, &maclen) ||
        maclen != 32) {
        explicit_bzero(key, sizeof key);
        return 1;
    }
    explicit_bzero(key, sizeof key);
    for (i = 0; i < 32; i++)
        snprintf(hex + 2 * i, 3, "%02x", mac[i]);
    hex[64] = '\n';
    hex[65] = '\0';
    explicit_bzero(mac, sizeof mac);
    rc = fputs(hex, stdout) < 0 || fflush(stdout) != 0;
    explicit_bzero(hex, sizeof hex);
    return rc;
}

int main(int argc, char **argv)
{
    char *pam_user = NULL;
    int rc;

    sanitize(&pam_user);
    openlog("bayouos-pin-chkpwd", LOG_PID, LOG_AUTHPRIV);

    if (argc == 1)
        rc = do_verify(pam_user);
    else if (argc == 3 && strcmp(argv[1], "--set") == 0)
        rc = do_set(argv[2]);
    else if (argc == 3 && strcmp(argv[1], "--clear") == 0)
        rc = do_clear(argv[2]);
    else if (argc == 2 && strcmp(argv[1], "--init-wallet-key") == 0)
        rc = do_init_key();
    else if ((argc == 2 || argc == 3) && strcmp(argv[1], "--wallet-secret") == 0)
        rc = do_wallet_secret(argc == 3 ? argv[2] : NULL, pam_user);
    else
        die_usage();
    free(pam_user);
    closelog();
    return rc;
}
