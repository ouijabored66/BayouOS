/* BayouOS bayousignin: "Sign-in" page (Password / PIN / Password and PIN). */
#ifndef BAYOUSIGNIN_SIGNINVIEWSTEP_H
#define BAYOUSIGNIN_SIGNINVIEWSTEP_H

#include "DllMacro.h"
#include "utils/PluginFactory.h"
#include "viewpages/ViewStep.h"

#include <QObject>

class QLabel;
class QLineEdit;
class QRadioButton;
class QWidget;

class PLUGINDLLEXPORT SigninViewStep : public Calamares::ViewStep
{
    Q_OBJECT

public:
    explicit SigninViewStep( QObject* parent = nullptr );
    ~SigninViewStep() override;

    QString prettyName() const override;
    QWidget* widget() override;

    bool isNextEnabled() const override;
    bool isBackEnabled() const override;
    bool isAtBeginning() const override;
    bool isAtEnd() const override;

    Calamares::JobList jobs() const override;

    void onActivate() override;
    void onLeave() override;
    void setConfigurationMap( const QVariantMap& configurationMap ) override;

    /* "password", "pin" or "both". */
    QString mode() const;

private:
    void updateState();
    void storeMode() const;

    QWidget* m_widget;
    QRadioButton* m_password;
    QRadioButton* m_pin;
    QRadioButton* m_both;
    QWidget* m_pinBox;
    QLineEdit* m_pin1;
    QLineEdit* m_pin2;
    QLabel* m_status;
    bool m_valid = true;
    mutable Calamares::JobList m_jobs;
};

CALAMARES_PLUGIN_FACTORY_DECLARATION( SigninViewStepFactory )

#endif
