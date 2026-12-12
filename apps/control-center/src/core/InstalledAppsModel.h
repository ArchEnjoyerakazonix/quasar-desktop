#pragma once

#include <QAbstractListModel>
#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>

namespace gf {

struct AppItem {
    QString id;          // e.g. "firefox.desktop"
    QString name;        // e.g. "Firefox"
    QString comment;     // e.g. "Web Browser"
    QString icon;        // icon name or absolute path
    QString exec;
    QString source;      // "Pacman / Native" or "Flatpak"
    QString version;
};

class InstalledAppsModel : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(int totalApps READ totalApps NOTIFY appsChanged)
    Q_PROPERTY(int nativeCount READ nativeCount NOTIFY appsChanged)
    Q_PROPERTY(int flatpakCount READ flatpakCount NOTIFY appsChanged)
    Q_PROPERTY(QString filterType READ filterType WRITE setFilterType NOTIFY filterChanged)
    Q_PROPERTY(QString searchQuery READ searchQuery WRITE setSearchQuery NOTIFY filterChanged)

public:
    enum Roles {
        IdRole = Qt::UserRole + 1,
        NameRole,
        CommentRole,
        IconRole,
        ExecRole,
        SourceRole,
        VersionRole
    };

    explicit InstalledAppsModel(QObject *parent = nullptr);

    static InstalledAppsModel *create(QQmlEngine *, QJSEngine *);
    static InstalledAppsModel *global();

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    int totalApps() const { return m_allApps.size(); }
    int nativeCount() const { return m_nativeCount; }
    int flatpakCount() const { return m_flatpakCount; }
    QString filterType() const { return m_filterType; }
    void setFilterType(const QString &type);
    QString searchQuery() const { return m_searchQuery; }
    void setSearchQuery(const QString &q);

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void launchApp(const QString &id);

signals:
    void appsChanged();
    void filterChanged();

private:
    void scanDesktopFiles();
    void updateFilteredList();

    QList<AppItem> m_allApps;
    QList<AppItem> m_filteredApps;
    int m_nativeCount = 0;
    int m_flatpakCount = 0;
    QString m_filterType = QStringLiteral("All");
    QString m_searchQuery;
};

} // namespace gf
