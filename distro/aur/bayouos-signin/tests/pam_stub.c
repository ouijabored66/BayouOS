/* pam_stub <logfile> [...]: stands in for pam_kwallet5 in tests; the
 * auth hook appends the PAM_AUTHTOK it sees to <logfile>. Test-only. */
#include <stdio.h>
#define PAM_SM_AUTH
#define PAM_SM_SESSION
#include <security/pam_modules.h>

PAM_EXTERN int pam_sm_authenticate(pam_handle_t *pamh, int flags, int argc, const char **argv)
{
    const void *tok = NULL;
    FILE *f;
    (void)flags;
    if (argc < 1 || !(f = fopen(argv[0], "a")))
        return PAM_IGNORE;
    pam_get_item(pamh, PAM_AUTHTOK, &tok);
    fprintf(f, "%s\n", tok ? (const char *)tok : "(null)");
    fclose(f);
    return PAM_IGNORE;
}

#define STUB(name) \
    PAM_EXTERN int name(pam_handle_t *pamh, int flags, int argc, const char **argv) \
    { (void)pamh; (void)flags; (void)argc; (void)argv; return PAM_IGNORE; }
STUB(pam_sm_setcred)
STUB(pam_sm_acct_mgmt)
STUB(pam_sm_open_session)
STUB(pam_sm_close_session)
