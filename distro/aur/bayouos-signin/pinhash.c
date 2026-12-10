/* BayouOS sign-in: shared PIN helpers. See pinhash.h. */
#define _GNU_SOURCE
#include "pinhash.h"

#include <crypt.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/random.h>
#include <sys/stat.h>
#include <unistd.h>

int bayou_pin_valid(const char *pin)
{
    size_t n = 0;
    if (!pin)
        return 0;
    for (; pin[n]; n++) {
        if (pin[n] < '0' || pin[n] > '9' || n >= BAYOU_PIN_MAX)
            return 0;
    }
    return n >= BAYOU_PIN_MIN;
}

int bayou_pin_weak(const char *pin)
{
    size_t n = strlen(pin), i;
    int same = 1, up = 1, down = 1;
    for (i = 1; i < n; i++) {
        same &= pin[i] == pin[0];
        up &= pin[i] == pin[i - 1] + 1;
        down &= pin[i] == pin[i - 1] - 1;
    }
    return n < 2 || same || up || down;
}

int bayou_user_valid(const char *name)
{
    size_t i;
    if (!name || !name[0] || strlen(name) > 32)
        return 0;
    if (!((name[0] >= 'a' && name[0] <= 'z') || name[0] == '_'))
        return 0;
    for (i = 1; name[i]; i++) {
        char c = name[i];
        if (!((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_' || c == '-'))
            return 0;
    }
    return 1;
}

int bayou_ct_equal(const void *a, const void *b, size_t n)
{
    const volatile unsigned char *x = a, *y = b;
    unsigned char d = 0;
    size_t i;
    for (i = 0; i < n; i++)
        d |= x[i] ^ y[i];
    return d == 0;
}

int bayou_random(void *buf, size_t n)
{
    unsigned char *p = buf;
    while (n > 0) {
        ssize_t r = getrandom(p, n, 0);
        if (r < 0) {
            if (errno == EINTR)
                continue;
            return -1;
        }
        p += r;
        n -= (size_t)r;
    }
    return 0;
}

static int hash_with(const char *prefix, unsigned long count, const char *pin,
                     char *out, size_t outlen)
{
    char salt[CRYPT_GENSALT_OUTPUT_SIZE];
    struct crypt_data *cd;
    const char *h;
    int rc = -1;

    if (!crypt_gensalt_rn(prefix, count, NULL, 0, salt, sizeof salt) || salt[0] == '*')
        return -1;
    cd = calloc(1, sizeof *cd);
    if (!cd)
        return -1;
    h = crypt_r(pin, salt, cd);
    if (h && h[0] != '*' && strncmp(h, prefix, strlen(prefix)) == 0 && strlen(h) < outlen) {
        strcpy(out, h);
        rc = 0;
    }
    explicit_bzero(cd, sizeof *cd);
    free(cd);
    return rc;
}

int bayou_pin_hash(const char *pin, char *out, size_t outlen)
{
    if (!bayou_pin_valid(pin))
        return -1;
    if (hash_with("$y$", 0, pin, out, outlen) == 0)
        return 0;
    return hash_with("$6$", 100000, pin, out, outlen);
}

int bayou_pin_verify(const char *pin, const char *hash)
{
    struct crypt_data *cd;
    const char *h;
    int ok = 0;
    size_t n = strlen(hash);

    if (n < 4 || hash[0] != '$')
        return 0;
    cd = calloc(1, sizeof *cd);
    if (!cd)
        return 0;
    h = crypt_r(pin, hash, cd);
    if (h && h[0] != '*' && strlen(h) == n)
        ok = bayou_ct_equal(h, hash, n);
    explicit_bzero(cd, sizeof *cd);
    free(cd);
    return ok;
}

int bayou_write_atomic(const char *dir, const char *name,
                       const void *data, size_t len, mode_t mode)
{
    char tmp[PATH_MAX], dst[PATH_MAX];
    const char *p = data;
    int fd, saved;

    if (snprintf(tmp, sizeof tmp, "%s/.%s.XXXXXX", dir, name) >= (int)sizeof tmp ||
        snprintf(dst, sizeof dst, "%s/%s", dir, name) >= (int)sizeof dst) {
        errno = ENAMETOOLONG;
        return -1;
    }
    fd = mkostemp(tmp, O_CLOEXEC);
    if (fd < 0)
        return -1;
    if (fchmod(fd, mode) != 0 || (geteuid() == 0 && fchown(fd, 0, 0) != 0))
        goto fail;
    while (len > 0) {
        ssize_t w = write(fd, p, len);
        if (w < 0) {
            if (errno == EINTR)
                continue;
            goto fail;
        }
        p += w;
        len -= (size_t)w;
    }
    if (fsync(fd) != 0)
        goto fail;
    if (close(fd) != 0) {
        fd = -1;
        goto fail;
    }
    fd = -1;
    if (rename(tmp, dst) != 0)
        goto fail;
    return 0;
fail:
    saved = errno;
    if (fd >= 0)
        close(fd);
    unlink(tmp);
    errno = saved;
    return -1;
}
