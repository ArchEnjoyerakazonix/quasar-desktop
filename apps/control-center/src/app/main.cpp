#include <QCommandLineParser>
#include <QDir>
#include <QFontDatabase>
#include <QGuiApplication>
#include <QProcess>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QTimer>

#include "DBusNotifier.h"
#include "HyprlandBackend.h"
#include "NavigationController.h"
#include "SettingsController.h"
#include "SettingsStore.h"
#include "ThemeManager.h"
#include "ThumbnailCache.h"

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    QCoreApplication::setApplicationName(QStringLiteral("quasar-control-center"));
    QCoreApplication::setApplicationVersion(QStringLiteral(QUASAR_VERSION));
    QCoreApplication::setOrganizationName(QStringLiteral("Quasar"));
    QGuiApplication::setDesktopFileName(QStringLiteral("org.quasar.Settings"));

    // We ship our own look; never inherit a platform style.
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    // Register all custom fonts
    const QString fontsDir = QDir::homePath() + QStringLiteral("/.local/share/fonts");
    QDir dir(fontsDir);
    for (const QString &file : dir.entryList({QStringLiteral("*.ttf"), QStringLiteral("*.otf")}, QDir::Files)) {
        QFontDatabase::addApplicationFont(dir.absoluteFilePath(file));
    }

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Quasar Control Center"));
    parser.addHelpOption();
    parser.addVersionOption();
    parser.addPositionalArgument(QStringLiteral("deeplink"),
                                 QStringLiteral("quasar-settings://<category>/<page>[?highlight=key]"));
    parser.process(app);

    const QStringList args = parser.positionalArguments();
    const QString deepLink = args.isEmpty() ? QString() : args.first();

    // ---- settings backend, before any QML exists -----------------------
    gf::SettingsStore *store = gf::SettingsStore::instance();
    store->load();

    // Never lose the last 400 ms of edits on quit.
    QObject::connect(&app, &QCoreApplication::aboutToQuit, store, [store] { store->flush(); });

    // ---- single instance via D-Bus name ownership (approved) -----------
    auto *notifier = new gf::DBusNotifier(store, &app);
    if (!notifier->tryOwnService()) {
        if (gf::DBusNotifier::callActivateOnRunning(deepLink)) {
            qInfo("Quasar Control Center is already running; raised the existing window.");
            QProcess::startDetached(QStringLiteral("hyprctl"),
                {QStringLiteral("dispatch"), QStringLiteral("hl.dsp.focus({ window = \"class:org.quasar.Settings\" })")});
            return 0;
        }
        qWarning("Could not reach the running instance; starting a second window anyway.");
    }
    notifier->registerObject();

    // Phase 4: settings.json now drives the compositor.
    new gf::HyprlandBackend(store, &app);

    // Themes broadcast ThemeApplied so Quickshell can restyle without a reload.
    gf::ThemeManager::global()->setNotifier(notifier);

    QQmlApplicationEngine engine;
    engine.loadFromModule("Quasar.App", "Main");
    if (engine.rootObjects().isEmpty())
        return -1;

    auto *nav = engine.singletonInstance<NavigationController *>("Quasar.Core", "Nav");

    // Make sure the QML singleton exists so SettingsValue instances and the
    // snackbar are wired up even before the first page touches Settings.
    engine.singletonInstance<SettingsController *>("Quasar.Core", "Settings");

    if (!deepLink.isEmpty() && nav)
        nav->openDeepLink(deepLink);

    // A second launch asks us to come to the front and follow its deep link.
    QObject::connect(notifier, &gf::DBusNotifier::activationRequested, &app,
                     [&engine, nav](const QString &link) {
                         const auto roots = engine.rootObjects();
                         if (!roots.isEmpty()) {
                             if (auto *window = qobject_cast<QQuickWindow *>(roots.first())) {
                                 window->show();
                                 window->raise();
                                 window->requestActivate();
                             }
                         }
                         QProcess::startDetached(QStringLiteral("hyprctl"),
                             {QStringLiteral("dispatch"), QStringLiteral("hl.dsp.focus({ window = \"class:org.quasar.Settings\" })")});
                         if (nav && !link.isEmpty())
                             nav->openDeepLink(link);
                     });

    // Housekeeping once the window is up and idle, never during startup.
    QTimer::singleShot(5000, &app, [] { gf::ThumbnailCache::global()->sweep(30); });

    return app.exec();
}
