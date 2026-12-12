#pragma once

#include <QObject>
#include <QProcess>
#include <QtQml/qqml.h>
#include <QDir>

namespace gf {

class AppModel : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    
    Q_PROPERTY(QString defaultWebBrowser READ defaultWebBrowser WRITE setDefaultWebBrowser NOTIFY defaultWebBrowserChanged)
    Q_PROPERTY(QStringList availableBrowsers READ availableBrowsers CONSTANT)

public:
    explicit AppModel(QObject *parent = nullptr);

    QString defaultWebBrowser() const { return m_defaultWebBrowser; }
    void setDefaultWebBrowser(const QString &browser);
    
    QStringList availableBrowsers() const { return m_availableBrowsers; }
    
    Q_INVOKABLE void refresh();

signals:
    void defaultWebBrowserChanged();

private:
    QString m_defaultWebBrowser;
    QStringList m_availableBrowsers;
};

} // namespace gf
