/* BayouOS bayousignin page. Only the mode goes to GlobalStorage
 * ("bayouSigninMode"); the PIN lives in the two line edits until jobs()
 * copies it into the job's private buffer and clears the fields. The
 * PIN is never logged or stored anywhere else. */
#include "SigninViewStep.h"

#include "SigninJob.h"
#include "pinhash.h"

#include "GlobalStorage.h"
#include "JobQueue.h"

#include <QButtonGroup>
#include <QLabel>
#include <QLineEdit>
#include <QRadioButton>
#include <QRegularExpressionValidator>
#include <QVBoxLayout>

#include <cstring>

CALAMARES_PLUGIN_FACTORY_DEFINITION( SigninViewStepFactory, registerPlugin< SigninViewStep >(); )

namespace
{
QLabel*
hint( const QString& text, QWidget* parent )
{
    auto* l = new QLabel( text, parent );
    l->setWordWrap( true );
    l->setIndent( 24 );
    return l;
}

QLineEdit*
pinEdit( const QString& placeholder, const QString& name, QWidget* parent )
{
    auto* e = new QLineEdit( parent );
    e->setObjectName( name );
    e->setEchoMode( QLineEdit::Password );
    e->setMaxLength( BAYOU_PIN_MAX );
    e->setValidator( new QRegularExpressionValidator( QRegularExpression( QStringLiteral( "^[0-9]{0,12}$" ) ), e ) );
    e->setInputMethodHints( Qt::ImhDigitsOnly | Qt::ImhHiddenText | Qt::ImhSensitiveData | Qt::ImhNoPredictiveText );
    e->setPlaceholderText( placeholder );
    e->setContextMenuPolicy( Qt::NoContextMenu );
    return e;
}
}  // namespace

SigninViewStep::SigninViewStep( QObject* parent )
    : Calamares::ViewStep( parent )
    , m_widget( new QWidget )
{
    auto* layout = new QVBoxLayout( m_widget );
    auto* title = new QLabel( tr( "How do you want to sign in?" ), m_widget );
    QFont f = title->font();
    f.setBold( true );
    title->setFont( f );
    layout->addWidget( title );

    m_password = new QRadioButton( tr( "Password" ), m_widget );
    m_password->setObjectName( QStringLiteral( "modePassword" ) );
    m_pin = new QRadioButton( tr( "PIN" ), m_widget );
    m_pin->setObjectName( QStringLiteral( "modePin" ) );
    m_both = new QRadioButton( tr( "Password and PIN" ), m_widget );
    m_both->setObjectName( QStringLiteral( "modeBoth" ) );
    auto* group = new QButtonGroup( m_widget );
    group->addButton( m_password );
    group->addButton( m_pin );
    group->addButton( m_both );
    m_password->setChecked( true );

    layout->addWidget( m_password );
    layout->addWidget( hint( tr( "Sign in with your password" ), m_widget ) );
    layout->addWidget( m_pin );
    layout->addWidget( hint( tr( "Sign in with a numeric PIN (4-12 digits). Your password still works as a "
                                 "fallback and is used for administrator tasks" ),
                             m_widget ) );
    layout->addWidget( m_both );
    layout->addWidget( hint( tr( "PIN for sign-in and the lock screen; your full password for administrator "
                                 "tasks (sudo, system prompts)" ),
                             m_widget ) );

    m_pinBox = new QWidget( m_widget );
    auto* pinLayout = new QVBoxLayout( m_pinBox );
    m_pin1 = pinEdit( tr( "PIN" ), QStringLiteral( "pin1" ), m_pinBox );
    m_pin2 = pinEdit( tr( "Repeat PIN" ), QStringLiteral( "pin2" ), m_pinBox );
    m_status = new QLabel( m_pinBox );
    m_status->setObjectName( QStringLiteral( "status" ) );
    m_status->setWordWrap( true );
    pinLayout->addWidget( m_pin1 );
    pinLayout->addWidget( m_pin2 );
    pinLayout->addWidget( m_status );
    layout->addWidget( m_pinBox );
    layout->addStretch();

    for ( auto* b : { m_password, m_pin, m_both } )
    {
        connect( b, &QRadioButton::toggled, this, &SigninViewStep::updateState );
    }
    connect( m_pin1, &QLineEdit::textChanged, this, &SigninViewStep::updateState );
    connect( m_pin2, &QLineEdit::textChanged, this, &SigninViewStep::updateState );
    updateState();
}

SigninViewStep::~SigninViewStep()
{
    if ( m_widget && m_widget->parent() == nullptr )
    {
        m_widget->deleteLater();
    }
}

QString
SigninViewStep::prettyName() const
{
    return tr( "Sign-in" );
}

QWidget*
SigninViewStep::widget()
{
    return m_widget;
}

QString
SigninViewStep::mode() const
{
    if ( m_pin->isChecked() )
    {
        return QStringLiteral( "pin" );
    }
    if ( m_both->isChecked() )
    {
        return QStringLiteral( "both" );
    }
    return QStringLiteral( "password" );
}

void
SigninViewStep::updateState()
{
    const bool wantPin = !m_password->isChecked();
    m_pinBox->setVisible( wantPin );
    m_pinBox->setEnabled( wantPin );

    QString msg;
    bool valid = true;
    if ( wantPin )
    {
        const QString a = m_pin1->text(), b = m_pin2->text();
        const QByteArray la = a.toLatin1();
        if ( a.size() < BAYOU_PIN_MIN )
        {
            msg = tr( "At least 4 digits" );
            valid = false;
        }
        else if ( !bayou_pin_valid( la.constData() ) )
        {
            msg = tr( "Digits only, at most 12" );
            valid = false;
        }
        else if ( bayou_pin_weak( la.constData() ) )
        {
            msg = tr( "This PIN is too easy to guess (repeated or sequential digits)" );
            valid = false;
        }
        else if ( a != b )
        {
            msg = tr( "PINs do not match" );
            valid = false;
        }
    }
    m_status->setText( msg );
    if ( valid != m_valid )
    {
        m_valid = valid;
        emit nextStatusChanged( valid );
    }
    storeMode();
}

void
SigninViewStep::storeMode() const
{
    if ( auto* q = Calamares::JobQueue::instance() )
    {
        q->globalStorage()->insert( QStringLiteral( "bayouSigninMode" ), mode() );
    }
}

bool
SigninViewStep::isNextEnabled() const
{
    return m_valid;
}

bool
SigninViewStep::isBackEnabled() const
{
    return true;
}

bool
SigninViewStep::isAtBeginning() const
{
    return true;
}

bool
SigninViewStep::isAtEnd() const
{
    return true;
}

Calamares::JobList
SigninViewStep::jobs() const
{
    // jobs() may be asked twice; the PIN is gone after the first call.
    if ( !m_jobs.isEmpty() )
    {
        return m_jobs;
    }
    const QString m = mode();
    char pin[ 16 ] = { 0 };
    if ( m != QLatin1String( "password" ) )
    {
        QByteArray tmp = m_pin1->text().toLatin1();
        if ( static_cast< size_t >( tmp.size() ) < sizeof pin )
        {
            std::memcpy( pin, tmp.constData(), static_cast< size_t >( tmp.size() ) );
        }
        explicit_bzero( tmp.data(), static_cast< size_t >( tmp.size() ) );
        // Best effort: Qt may keep copies of the text in freed memory.
        m_pin1->clear();
        m_pin2->clear();
    }
    m_jobs.append( Calamares::job_ptr( new SigninJob( m, pin ) ) );
    explicit_bzero( pin, sizeof pin );
    return m_jobs;
}

void
SigninViewStep::onActivate()
{
    updateState();
}

void
SigninViewStep::onLeave()
{
    storeMode();
}

void
SigninViewStep::setConfigurationMap( const QVariantMap& )
{
}
