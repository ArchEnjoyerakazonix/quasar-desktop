#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QIcon>
#include "SessionController.h"

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    app.setApplicationName("quasar-session-dialog");
    app.setOrganizationName("Quasar");
    app.setDesktopFileName("org.quasar.SessionDialog");

    QQuickStyle::setStyle("Basic");

    SessionController sessionCtrl;

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("Session", &sessionCtrl);

    const QUrl url(QStringLiteral("qrc:/Main.qml"));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreated,
                     &app, [url](QObject *obj, const QUrl &objUrl) {
        if (!obj && url == objUrl)
            QCoreApplication::exit(-1);
    }, Qt::QueuedConnection);

    engine.load(url);

    return app.exec();
}
