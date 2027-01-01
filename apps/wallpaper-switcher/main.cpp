#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <QProcess>
#include <QDir>
#include <QStandardPaths>

int main(int argc, char *argv[])
{
    qputenv("QT_QUICK_CONTROLS_STYLE", "Basic");
    QGuiApplication app(argc, argv);
    app.setApplicationName("QuickSwitcher");
    app.setOrganizationName("ArchEnjoyer");

    QQmlApplicationEngine engine;
    const QUrl url(QStringLiteral("qrc:/shell.qml"));

    QObject::connect(&engine, &QQmlApplicationEngine::objectCreated,
                     &app, [url](QObject *obj, const QUrl &objUrl) {
        if (!obj && url == objUrl)
            QCoreApplication::exit(-1);
    }, Qt::QueuedConnection);

    // If running standalone, load local shell.qml directly
    QString localQml = QDir(app.applicationDirPath()).filePath("../qml-switcher/shell.qml");
    if (QFile::exists(localQml)) {
        engine.load(QUrl::fromLocalFile(localQml));
    } else {
        engine.load(url);
    }

    return app.exec();
}
