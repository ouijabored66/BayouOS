/* BayouOS bayousignin: "Configure sign-in" job. */
#ifndef BAYOUSIGNIN_SIGNINJOB_H
#define BAYOUSIGNIN_SIGNINJOB_H

#include "Job.h"

#include <QString>

class SigninJob : public Calamares::Job
{
    Q_OBJECT
public:
    /* pin: NUL-terminated digits (ignored for mode "password"); copied
     * into a fixed buffer that is wiped after exec() and on destruction. */
    SigninJob( const QString& mode, const char* pin, QObject* parent = nullptr );
    ~SigninJob() override;

    QString prettyName() const override;
    Calamares::JobResult exec() override;

    /* Does the work against an explicit target root (testable). */
    Calamares::JobResult apply( const QString& root, const QString& user );

private:
    QString m_mode;
    char m_pin[ 16 ];
};

#endif
