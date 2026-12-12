#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>

namespace gf {

struct DefaultAppCategory {
    QString id;          // "browser", "filemanager", "mail", "terminal", "editor"
    QString name;        // "Web Browser"
    QString mimeType;    // "x-scheme-handler/https"
    QString currentApp;  // "vivaldi-stable.desktop"
    QString currentName; // "Vivaldi"
    QString currentIcon;
    QVariantList availableApps;
};

class DefaultAppsModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QVariantList categories READ categories NOTIFY categoriesChanged)
    Q_PROPERTY(QString defaultBrowser READ defaultBrowser NOTIFY categoriesChanged)
    Q_PROPERTY(QString defaultFileManager READ defaultFileManager NOTIFY categoriesChanged)
    Q_PROPERTY(QString defaultTerminal READ defaultTerminal NOTIFY categoriesChanged)
    Q_PROPERTY(QString defaultEditor READ defaultEditor NOTIFY categoriesChanged)

public:
    explicit DefaultAppsModel(QObject *parent = nullptr);

    static DefaultAppsModel *create(QQmlEngine *, QJSEngine *);
    static DefaultAppsModel *global();

    QVariantList categories() const { return m_categories; }
    QString defaultBrowser() const { return m_defaultBrowser; }
    QString defaultFileManager() const { return m_defaultFileManager; }
    QString defaultTerminal() const { return m_defaultTerminal; }
    QString defaultEditor() const { return m_defaultEditor; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void setDefaultApp(const QString &categoryId, const QString &desktopFile);

signals:
    void categoriesChanged();
    void operationFinished(bool success, const QString &message);

private:
    void queryAssociations();
    void scanAvailableApps();

    QVariantList m_categories;
    QString m_defaultBrowser;
    QString m_defaultFileManager;
    QString m_defaultTerminal;
    QString m_defaultEditor;
};

} // namespace gf
