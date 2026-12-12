#include "InstalledAppsModel.h"

#include <QDir>
#include <QFile>
#include <QLoggingCategory>
#include <QProcess>
#include <QSettings>

Q_LOGGING_CATEGORY(lcInstApps, "quasar.installedapps")

namespace gf {

static InstalledAppsModel *s_instInstance = nullptr;

InstalledAppsModel::InstalledAppsModel(QObject *parent)
    : QAbstractListModel(parent)
{
    s_instInstance = this;
    scanDesktopFiles();
}

InstalledAppsModel *InstalledAppsModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

InstalledAppsModel *InstalledAppsModel::global()
{
    if (!s_instInstance)
        s_instInstance = new InstalledAppsModel();
    return s_instInstance;
}

int InstalledAppsModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid()) return 0;
    return m_filteredApps.size();
}

QVariant InstalledAppsModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_filteredApps.size())
        return QVariant();

    const auto &app = m_filteredApps.at(index.row());
    switch (role) {
    case IdRole: return app.id;
    case NameRole: return app.name;
    case CommentRole: return app.comment;
    case IconRole: return app.icon;
    case ExecRole: return app.exec;
    case SourceRole: return app.source;
    case VersionRole: return app.version;
    }
    return QVariant();
}

QHash<int, QByteArray> InstalledAppsModel::roleNames() const
{
    return {
        {IdRole, "id"},
        {NameRole, "name"},
        {CommentRole, "comment"},
        {IconRole, "icon"},
        {ExecRole, "exec"},
        {SourceRole, "source"},
        {VersionRole, "version"}
    };
}

void InstalledAppsModel::setFilterType(const QString &type)
{
    if (m_filterType != type) {
        m_filterType = type;
        emit filterChanged();
        updateFilteredList();
    }
}

void InstalledAppsModel::setSearchQuery(const QString &q)
{
    if (m_searchQuery != q) {
        m_searchQuery = q;
        emit filterChanged();
        updateFilteredList();
    }
}

void InstalledAppsModel::refresh()
{
    scanDesktopFiles();
}

void InstalledAppsModel::launchApp(const QString &id)
{
    QProcess::startDetached(QStringLiteral("gtk-launch"), {id});
}

void InstalledAppsModel::scanDesktopFiles()
{
    m_allApps.clear();
    m_nativeCount = 0;
    m_flatpakCount = 0;

    QStringList searchDirs = {
        QDir::homePath() + QStringLiteral("/.local/share/applications"),
        QStringLiteral("/usr/share/applications"),
        QStringLiteral("/usr/local/share/applications"),
        QDir::homePath() + QStringLiteral("/.local/share/flatpak/exports/share/applications"),
        QStringLiteral("/var/lib/flatpak/exports/share/applications")
    };

    QSet<QString> seenIds;

    for (const QString &dirPath : searchDirs) {
        QDir dir(dirPath);
        if (!dir.exists()) continue;

        const auto entries = dir.entryInfoList({QStringLiteral("*.desktop")}, QDir::Files);
        for (const QFileInfo &info : entries) {
            const QString id = info.fileName();
            if (seenIds.contains(id)) continue;

            QSettings ini(info.absoluteFilePath(), QSettings::IniFormat);
            ini.beginGroup(QStringLiteral("Desktop Entry"));
            if (ini.value(QStringLiteral("NoDisplay"), false).toBool()) continue;
            if (ini.value(QStringLiteral("Hidden"), false).toBool()) continue;

            const QString name = ini.value(QStringLiteral("Name")).toString();
            if (name.isEmpty()) continue;

            AppItem item;
            item.id = id;
            item.name = name;
            item.comment = ini.value(QStringLiteral("Comment")).toString();
            item.icon = ini.value(QStringLiteral("Icon")).toString();
            item.exec = ini.value(QStringLiteral("Exec")).toString();

            if (info.absoluteFilePath().contains(QLatin1String("flatpak"))) {
                item.source = QStringLiteral("Flatpak");
                m_flatpakCount++;
            } else {
                item.source = QStringLiteral("Native (Pacman/AUR)");
                m_nativeCount++;
            }

            seenIds.insert(id);
            m_allApps.append(item);
        }
    }

    std::sort(m_allApps.begin(), m_allApps.end(), [](const AppItem &a, const AppItem &b) {
        return a.name.compare(b.name, Qt::CaseInsensitive) < 0;
    });

    updateFilteredList();
    emit appsChanged();
}

void InstalledAppsModel::updateFilteredList()
{
    beginResetModel();
    m_filteredApps.clear();

    for (const auto &app : m_allApps) {
        if (m_filterType == QLatin1String("Native") && !app.source.startsWith(QLatin1String("Native")))
            continue;
        if (m_filterType == QLatin1String("Flatpak") && app.source != QLatin1String("Flatpak"))
            continue;

        if (!m_searchQuery.trimmed().isEmpty()) {
            const QString q = m_searchQuery.toLower();
            if (!app.name.toLower().contains(q) && !app.comment.toLower().contains(q) && !app.id.toLower().contains(q))
                continue;
        }

        m_filteredApps.append(app);
    }
    endResetModel();
}

} // namespace gf
