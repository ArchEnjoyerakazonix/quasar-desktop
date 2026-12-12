#include "AutostartModel.h"

#include <QDir>
#include <QFile>
#include <QSettings>
#include <QFileInfo>
#include <QStandardPaths>

#include <algorithm>

namespace gf {

AutostartModel::AutostartModel(QObject *parent)
    : QAbstractListModel(parent)
{
    refresh();
}

int AutostartModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid()) return 0;
    return m_entries.size();
}

QVariant AutostartModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_entries.size())
        return QVariant();

    const auto &entry = m_entries[index.row()];
    switch (role) {
    case IdRole: return entry.id;
    case NameRole: return entry.name;
    case IconRole: return entry.icon;
    case EnabledRole: return entry.enabled;
    }
    return QVariant();
}

QHash<int, QByteArray> AutostartModel::roleNames() const
{
    return {
        {IdRole, "appId"},
        {NameRole, "name"},
        {IconRole, "iconName"},
        {EnabledRole, "entryEnabled"}
    };
}

void AutostartModel::refresh()
{
    beginResetModel();
    m_entries.clear();
    
    QDir autostartDir(QStandardPaths::writableLocation(QStandardPaths::ConfigLocation) + "/autostart");
    if (!autostartDir.exists()) {
        autostartDir.mkpath(".");
    }
    
    // In a real system, we'd also read /etc/xdg/autostart
    // For now, let's just parse the user's autostart directory to keep it simple.
    
    QStringList filters;
    filters << "*.desktop";
    autostartDir.setNameFilters(filters);
    
    for (const QFileInfo &info : autostartDir.entryInfoList()) {
        QSettings desktopFile(info.absoluteFilePath(), QSettings::IniFormat);
        desktopFile.beginGroup("Desktop Entry");
        
        AutostartEntry entry;
        entry.id = info.fileName();
        entry.name = desktopFile.value("Name", entry.id).toString();
        entry.icon = desktopFile.value("Icon", "application-x-executable").toString();
        
        // In autostart, Hidden=true means it's disabled.
        entry.enabled = !desktopFile.value("Hidden", false).toBool();
        
        desktopFile.endGroup();
        m_entries.append(entry);
    }
    
    endResetModel();
    emit changed();
}

void AutostartModel::setEnabled(const QString &id, bool enabled)
{
    QString path = QStandardPaths::writableLocation(QStandardPaths::ConfigLocation) + "/autostart/" + id;
    QSettings desktopFile(path, QSettings::IniFormat);
    desktopFile.beginGroup("Desktop Entry");
    desktopFile.setValue("Hidden", !enabled);
    desktopFile.endGroup();
    desktopFile.sync();
    
    for (int i = 0; i < m_entries.size(); ++i) {
        if (m_entries[i].id == id) {
            m_entries[i].enabled = enabled;
            emit dataChanged(index(i), index(i));
            break;
        }
    }
}

namespace {

QString autostartDirPath()
{
    return QStandardPaths::writableLocation(QStandardPaths::ConfigLocation) + QStringLiteral("/autostart");
}

/// Every directory the XDG spec says applications are described in.
QStringList applicationDirs()
{
    QStringList dirs = QStandardPaths::standardLocations(QStandardPaths::ApplicationsLocation);
    dirs.removeDuplicates();
    return dirs;
}

QString findDesktopFile(const QString &desktopId)
{
    const QString name = desktopId.endsWith(QLatin1String(".desktop"))
                             ? desktopId
                             : desktopId + QStringLiteral(".desktop");
    for (const QString &dir : applicationDirs()) {
        const QString candidate = dir + QLatin1Char('/') + name;
        if (QFile::exists(candidate))
            return candidate;
    }
    return {};
}

} // namespace

bool AutostartModel::addApplication(const QString &desktopId)
{
    const QString source = findDesktopFile(desktopId);
    if (source.isEmpty()) {
        emit operationResult(false, tr("Could not find a desktop entry for %1").arg(desktopId));
        return false;
    }

    QDir().mkpath(autostartDirPath());
    const QString target = autostartDirPath() + QLatin1Char('/') + QFileInfo(source).fileName();
    if (QFile::exists(target)) {
        emit operationResult(false, tr("That application already starts automatically"));
        return false;
    }

    if (!QFile::copy(source, target)) {
        emit operationResult(false, tr("Could not write %1").arg(target));
        return false;
    }

    // A copied entry must be explicitly visible: some sources ship Hidden=true.
    QSettings entry(target, QSettings::IniFormat);
    entry.beginGroup(QStringLiteral("Desktop Entry"));
    entry.setValue(QStringLiteral("Hidden"), false);
    entry.setValue(QStringLiteral("X-GNOME-Autostart-enabled"), true);
    entry.endGroup();
    entry.sync();

    refresh();
    emit operationResult(true, tr("Added to startup"));
    return true;
}

bool AutostartModel::removeApplication(const QString &id)
{
    const QString path = autostartDirPath() + QLatin1Char('/') + id;
    if (!QFile::exists(path)) {
        emit operationResult(false, tr("This entry is provided by the system and cannot be removed here"));
        return false;
    }
    if (!QFile::remove(path)) {
        emit operationResult(false, tr("Could not remove %1").arg(id));
        return false;
    }
    refresh();
    emit operationResult(true, tr("Removed from startup"));
    return true;
}

QVariantList AutostartModel::candidates() const
{
    QStringList existing;
    for (const AutostartEntry &e : m_entries)
        existing << e.id;

    QVariantList out;
    QStringList seen;
    for (const QString &dir : applicationDirs()) {
        const QFileInfoList files = QDir(dir).entryInfoList({QStringLiteral("*.desktop")}, QDir::Files, QDir::Name);
        for (const QFileInfo &fi : files) {
            const QString id = fi.fileName();
            if (existing.contains(id) || seen.contains(id))
                continue;

            QSettings desktopFile(fi.absoluteFilePath(), QSettings::IniFormat);
            desktopFile.beginGroup(QStringLiteral("Desktop Entry"));
            const bool noDisplay = desktopFile.value(QStringLiteral("NoDisplay"), false).toBool();
            const QString name = desktopFile.value(QStringLiteral("Name")).toString();
            const QString type = desktopFile.value(QStringLiteral("Type")).toString();
            desktopFile.endGroup();

            // Only launchable, user-facing applications (I13).
            if (noDisplay || name.isEmpty() || type != QLatin1String("Application"))
                continue;

            seen << id;
            out.append(QVariantMap{ { QStringLiteral("id"), id }, { QStringLiteral("name"), name } });
        }
    }

    std::sort(out.begin(), out.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value(QStringLiteral("name")).toString().localeAwareCompare(
                   b.toMap().value(QStringLiteral("name")).toString()) < 0;
    });
    return out;
}

} // namespace gf
