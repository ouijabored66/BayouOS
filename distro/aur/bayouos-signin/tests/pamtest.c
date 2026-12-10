/* pamtest <confdir> <service> <user> <token>: pam_authenticate against a
 * private PAM config dir, answering every hidden/echo prompt with token.
 * Exit status = PAM return code (0 = success). Test-only. */
#include <security/pam_appl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int conv(int n, const struct pam_message **msg, struct pam_response **resp, void *data)
{
    struct pam_response *r = calloc((size_t)n, sizeof *r);
    int i;
    if (!r)
        return PAM_BUF_ERR;
    for (i = 0; i < n; i++) {
        if (msg[i]->msg_style == PAM_PROMPT_ECHO_OFF || msg[i]->msg_style == PAM_PROMPT_ECHO_ON)
            r[i].resp = strdup((const char *)data);
    }
    *resp = r;
    return PAM_SUCCESS;
}

int main(int argc, char **argv)
{
    struct pam_conv c = {conv, NULL};
    pam_handle_t *h = NULL;
    int rc;
    if (argc != 5)
        return 99;
    c.appdata_ptr = argv[4];
    rc = pam_start_confdir(argv[2], argv[3], &c, argv[1], &h);
    if (rc != PAM_SUCCESS)
        return 98;
    rc = pam_authenticate(h, 0);
    pam_end(h, rc);
    return rc;
}
