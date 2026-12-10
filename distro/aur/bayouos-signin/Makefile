# BayouOS sign-in: helper + PAM module. The Calamares plugin is built
# with CMake from calamares-module/ (see PKGBUILD).
CC ?= cc
WARN = -Wall -Wextra -Werror=implicit-function-declaration
HARDEN = -O2 -D_FORTIFY_SOURCE=2 -fstack-protector-strong
CFLAGS_ALL = $(CFLAGS) $(WARN) $(HARDEN) $(EXTRA_DEFS)
LDFLAGS_ALL = $(LDFLAGS) -Wl,-z,relro,-z,now

all: bayouos-pin-chkpwd pam_bayouos_wallet.so

bayouos-pin-chkpwd: bayouos-pin-chkpwd.c pinhash.c pinhash.h
	$(CC) $(CFLAGS_ALL) -fPIE -pie -o $@ bayouos-pin-chkpwd.c pinhash.c $(LDFLAGS_ALL) -lcrypt -lcrypto

pam_bayouos_wallet.so: pam_bayouos_wallet.c pinhash.c pinhash.h
	$(CC) $(CFLAGS_ALL) -fPIC -shared -o $@ pam_bayouos_wallet.c pinhash.c $(LDFLAGS_ALL) -lpam -lcrypt

clean:
	rm -f bayouos-pin-chkpwd pam_bayouos_wallet.so

.PHONY: all clean
