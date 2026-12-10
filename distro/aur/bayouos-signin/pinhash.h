/* BayouOS sign-in: shared PIN helpers (C, used by the setuid helper
 * and the Calamares bayousignin job). Depends only on libcrypt. */
#ifndef BAYOUOS_PINHASH_H
#define BAYOUOS_PINHASH_H

#include <stddef.h>
#include <sys/types.h>

#ifdef __cplusplus
extern "C" {
#endif

#define BAYOU_PIN_MIN 4
#define BAYOU_PIN_MAX 12
#define BAYOU_HASH_MAX 256

/* 1 if pin is 4..12 ASCII digits and nothing else. */
int bayou_pin_valid(const char *pin);
/* 1 if pin is all one digit or one straight ascending/descending run. */
int bayou_pin_weak(const char *pin);
/* 1 if name matches ^[a-z_][a-z0-9_-]*$ (max 32). */
int bayou_user_valid(const char *name);
/* yescrypt hash ($6$ rounds=100000 fallback). 0 on success. */
int bayou_pin_hash(const char *pin, char *out, size_t outlen);
/* 1 on match (constant-time compare of the crypt output). */
int bayou_pin_verify(const char *pin, const char *hash);
/* Constant-time equality of two buffers of length n. */
int bayou_ct_equal(const void *a, const void *b, size_t n);
/* Fill buf with n bytes from getrandom(). 0 on success. */
int bayou_random(void *buf, size_t n);
/* Write dir/name atomically (mkstemp + fchmod + fsync + rename);
 * chowns to root when euid is 0. 0 on success, -1 with errno. */
int bayou_write_atomic(const char *dir, const char *name,
                       const void *data, size_t len, mode_t mode);

#ifdef __cplusplus
}
#endif
#endif
