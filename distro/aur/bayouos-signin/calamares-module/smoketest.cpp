/* Offscreen smoke test: load the built plugin through its Calamares
 * factory, drive the page, run the job against a scratch root.
 * usage: bayousignin-smoketest <plugin.so> <scratch-root> <user> */
#include "GlobalStorage.h"
#include "Job.h"
#include "JobQueue.h"
#include "utils/PluginFactory.h"
#include "viewpages/ViewStep.h"

#include <QApplication>
#include <QLabel>
#include <QLineEdit>
#include <QPluginLoader>
#include <QRadioButton>

#include <cstdio>

static int failures = 0;
#define CHECK( c ) \
    do \
    { \
        if ( !( c ) ) \
        { \
            std::fprintf( stderr, "FAIL line %d: %s\n", __LINE__, #c ); \
            failures++; \
        } \
        else \
        { \
            std::printf( "ok: %s\n", #c ); \
        } \
    } while ( 0 )

int
main( int argc, char** argv )
{
    QApplication app( argc, argv );
    if ( argc != 4 )
    {
        return 2;
    }
    Calamares::JobQueue queue;
    auto* gs = queue.globalStorage();
    gs->insert( "rootMountPoint", QString::fromLocal8Bit( argv[ 2 ] ) );
    gs->insert( "username", QString::fromLocal8Bit( argv[ 3 ] ) );

    QPluginLoader loader( QString::fromLocal8Bit( argv[ 1 ] ) );
    auto* factory = qobject_cast< CalamaresPluginFactory* >( loader.instance() );
    CHECK( factory != nullptr );
    if ( !factory )
    {
        std::fprintf( stderr, "%s\n", qPrintable( loader.errorString() ) );
        return 1;
    }
    auto* step = factory->create< Calamares::ViewStep >();
    CHECK( step != nullptr );
    if ( !step )
    {
        return 1;
    }
    QWidget* w = step->widget();
    CHECK( w != nullptr );
    step->onActivate();
    CHECK( step->prettyName() == QStringLiteral( "Sign-in" ) );
    CHECK( step->isNextEnabled() );  // password default
    CHECK( gs->value( "bayouSigninMode" ).toString() == QStringLiteral( "password" ) );

    auto* pin = w->findChild< QRadioButton* >( "modePin" );
    auto* both = w->findChild< QRadioButton* >( "modeBoth" );
    auto* p1 = w->findChild< QLineEdit* >( "pin1" );
    auto* p2 = w->findChild< QLineEdit* >( "pin2" );
    auto* st = w->findChild< QLabel* >( "status" );
    CHECK( pin && both && p1 && p2 && st );

    pin->setChecked( true );
    CHECK( !step->isNextEnabled() );
    CHECK( st->text() == QStringLiteral( "At least 4 digits" ) );
    p1->setText( "1234" );
    p2->setText( "1234" );
    CHECK( !step->isNextEnabled() );  // sequential
    p1->setText( "0000" );
    p2->setText( "0000" );
    CHECK( !step->isNextEnabled() );  // repeated
    p1->clear();
    p1->insert( "12a" );  // typed input goes through the validator
    CHECK( p1->text().isEmpty() );
    p1->insert( "1234567890123" );
    CHECK( p1->text().isEmpty() || p1->text().size() <= 12 );
    p1->setText( "2580" );
    p2->setText( "2581" );
    CHECK( !step->isNextEnabled() );
    CHECK( st->text() == QStringLiteral( "PINs do not match" ) );
    p2->setText( "2580" );
    CHECK( step->isNextEnabled() );
    CHECK( p1->isVisibleTo( w ) );
    CHECK( gs->value( "bayouSigninMode" ).toString() == QStringLiteral( "pin" ) );

    // Back and forth: leave, switch, come back.
    step->onLeave();
    both->setChecked( true );
    step->onActivate();
    CHECK( step->isNextEnabled() );
    CHECK( gs->value( "bayouSigninMode" ).toString() == QStringLiteral( "both" ) );
    pin->setChecked( true );
    step->onLeave();

    // GlobalStorage must never hold the PIN.
    bool leak = false;
    for ( const auto& k : gs->keys() )
    {
        leak |= gs->value( k ).toString().contains( "2580" );
    }
    CHECK( !leak );

    auto jobs = step->jobs();
    CHECK( jobs.size() == 1 );
    CHECK( p1->text().isEmpty() && p2->text().isEmpty() );
    CHECK( step->jobs().size() == 1 && step->jobs().first() == jobs.first() );
    CHECK( jobs.first()->prettyName() == QStringLiteral( "Configure sign-in" ) );
    auto r = jobs.first()->exec();
    if ( !r )
    {
        std::fprintf( stderr, "job: %s / %s\n", qPrintable( r.message() ), qPrintable( r.details() ) );
    }
    CHECK( bool( r ) );

    delete step;
    std::printf( "smoketest: %d failure(s)\n", failures );
    return failures ? 1 : 0;
}
