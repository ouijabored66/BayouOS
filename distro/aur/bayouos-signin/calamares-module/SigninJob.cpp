/* BayouOS bayousignin: writes <root>/etc/bayouos/{signin-mode, pin/<user>,
 * wallet-master-key} (and the same into the Bedrock arch stratum's etc
 * when present). Same file formats as bayouos-pin-chkpwd --set /
 * --init-wallet-key; the PIN never leaves this process. */
#include "SigninJob.h"

#include "GlobalStorage.h"
#include "JobQueue.h"
#include "pinhash.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>

#include <cerrno>
#include <cstring>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

namespace
{
constexpr size_t keyLen = 32;

bool
ensureDir( const QByteArray& path, mode_t mode )
{
    struct stat st;
    if ( lstat( path.constData(), &st ) != 0 )
    {
        if ( errno != ENOENT || mkdir( path.constData(), mode ) != 0 )
        {
            return false;
        }
    }
    else if ( !S_ISDIR( st.st_mode ) )
    {
        return false;
    }
    return chmod( path.constData(), mode ) == 0 && ( geteuid() != 0 || chown( path.constData(), 0, 0 ) == 0 );
}

/* Existing valid key (re-run), so every layer and run share one key. */
bool
readKey( const QByteArray& path, unsigned char* key )
{
    int fd = open( path.constData(), O_RDONLY | O_NOFOLLOW | O_CLOEXEC );
    if ( fd < 0 )
    {
        return false;
    }
    unsigned char extra[ 1 ];
    bool ok = read( fd, key, keyLen ) == static_cast< ssize_t >( keyLen ) && read( fd, extra, 1 ) == 0;
    close( fd );
    return ok;
}
}  // namespace

SigninJob::SigninJob( const QString& mode, const char* pin, QObject* parent )
    : Calamares::Job( parent )
    , m_mode( mode )
{
    std::memset( m_pin, 0, sizeof m_pin );
    if ( pin && std::strlen( pin ) < sizeof m_pin )
    {
        std::strcpy( m_pin, pin );
    }
}

SigninJob::~SigninJob()
{
    explicit_bzero( m_pin, sizeof m_pin );
}

QString
SigninJob::prettyName() const
{
    return tr( "Configure sign-in" );
}

Calamares::JobResult
SigninJob::exec()
{
    auto* gs = Calamares::JobQueue::instance()->globalStorage();
    auto r = apply( gs->value( "rootMountPoint" ).toString(), gs->value( "username" ).toString() );
    explicit_bzero( m_pin, sizeof m_pin );
    return r;
}

Calamares::JobResult
SigninJob::apply( const QString& root, const QString& user )
{
    const QString title = tr( "Sign-in setup failed" );
    const bool wantPin = m_mode == QLatin1String( "pin" ) || m_mode == QLatin1String( "both" );
    if ( !( wantPin || m_mode == QLatin1String( "password" ) ) )
    {
        return Calamares::JobResult::error( title, tr( "Unknown sign-in mode." ) );
    }
    if ( root.isEmpty() || !QFileInfo( root ).isDir() )
    {
        return Calamares::JobResult::error( title, tr( "The target system is not mounted." ) );
    }
    const QByteArray userName = user.toLatin1();
    if ( !bayou_user_valid( userName.constData() ) )
    {
        return Calamares::JobResult::error( title, tr( "Invalid user name." ) );
    }
    if ( wantPin && ( !bayou_pin_valid( m_pin ) || bayou_pin_weak( m_pin ) ) )
    {
        return Calamares::JobResult::error( title, tr( "The PIN is not valid." ) );
    }

    QStringList layers { root + QStringLiteral( "/etc" ) };
    const QString stratum = root + QStringLiteral( "/bedrock/strata/arch/etc" );
    if ( QFileInfo( stratum ).isDir() )
    {
        layers << stratum;
    }

    char hash[ BAYOU_HASH_MAX ] = { 0 };
    unsigned char key[ keyLen ] = { 0 };
    auto wipe = [ & ]()
    {
        explicit_bzero( hash, sizeof hash );
        explicit_bzero( key, sizeof key );
    };
    if ( wantPin )
    {
        if ( bayou_pin_hash( m_pin, hash, sizeof hash - 1 ) != 0 )
        {
            wipe();
            return Calamares::JobResult::error( title, tr( "Could not hash the PIN." ) );
        }
        std::strcat( hash, "\n" );
        if ( !readKey( QFile::encodeName( layers.first() + QStringLiteral( "/bayouos/wallet-master-key" ) ), key )
             && bayou_random( key, keyLen ) != 0 )
        {
            wipe();
            return Calamares::JobResult::error( title, tr( "Could not generate the wallet key." ) );
        }
    }

    const QByteArray modeLine = m_mode.toLatin1() + '\n';
    for ( const QString& etc : layers )
    {
        const QByteArray dir = QFile::encodeName( etc + QStringLiteral( "/bayouos" ) );
        const QByteArray pinDir = dir + "/pin";
        auto fail = [ & ]( const QByteArray& what )
        {
            const QString detail = QString::fromLocal8Bit( what ) + QStringLiteral( ": " )
                + QString::fromLocal8Bit( std::strerror( errno ) );
            wipe();
            return Calamares::JobResult::error( title, detail );
        };
        if ( !ensureDir( dir, 0755 ) )
        {
            return fail( dir );
        }
        if ( bayou_write_atomic( dir.constData(), "signin-mode", modeLine.constData(), modeLine.size(), 0644 ) != 0 )
        {
            return fail( dir + "/signin-mode" );
        }
        if ( wantPin )
        {
            if ( !ensureDir( pinDir, 0700 ) )
            {
                return fail( pinDir );
            }
            if ( bayou_write_atomic( pinDir.constData(), userName.constData(), hash, std::strlen( hash ), 0600 ) != 0 )
            {
                return fail( pinDir + '/' + userName );
            }
            if ( bayou_write_atomic( dir.constData(), "wallet-master-key", key, keyLen, 0600 ) != 0 )
            {
                return fail( dir + "/wallet-master-key" );
            }
        }
        else
        {
            const QByteArray stale = pinDir + '/' + userName;
            if ( unlink( stale.constData() ) != 0 && errno != ENOENT )
            {
                return fail( stale );
            }
        }
    }
    wipe();
    return Calamares::JobResult::ok();
}
