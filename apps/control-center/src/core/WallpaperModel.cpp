#include "WallpaperModel.h"

#include "ColorPaletteModel.h"
#include "SettingsController.h"
#include "SettingsStore.h"
#include "ThumbnailCache.h"

#include <QCollator>
#include <QDir>
#include <QFileInfo>
#include <QImageReader>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLoggingCategory>
#include <QProcess>
#include <QRandomGenerator>
#include <QSet>
#include <QStandardPaths>
#include <QThread>
#include <QUrl>

#include <algorithm>

namespace gf {

Q_LOGGING_CATEGORY(lcWallpaper, "quasar.wallpaper")

namespace {
constexpr int kRescanDebounceMs = 250;
}

WallpaperModel::WallpaperModel(QObject *parent)
    : QAbstractListModel(parent)
{
    m_rescan.setSingleShot(true);
    m_rescan.setInterval(kRescanDebounceMs);
    connect(&m_rescan, &QTimer::timeout, this, &WallpaperModel::refresh);

    // Copying files into wallpaper folder fires directory events; debouncing turns that into one rescan.
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged,
            this, &WallpaperModel::scheduleRescan);

    // A thumbnail arriving is a data change, not a structural one: emit
    // dataChanged for the one row so the tile fades in without a reset.
    connect(ThumbnailCache::global(), &ThumbnailCache::thumbnailReady, this,
            [this](const QString &imagePath, const QString &) {
                const int row = indexOf(imagePath);
                if (row >= 0)
                    emit dataChanged(index(row), index(row), {ThumbUrlRole});
            });

    connect(&m_slideshowTimer, &QTimer::timeout, this, &WallpaperModel::triggerSlideshowStep);

    auto *store = SettingsStore::instance();
    connect(store, &SettingsStore::changed, this,
            [this](const QString &path, const QVariant &, const QVariant &, SettingsStore::Origin) {
                if (path.startsWith(QLatin1String("desktop.wallpaper.slideshow."))) {
                    updateSlideshow();
                }
            });

    updateSlideshow();
}

QStringList WallpaperModel::nameFilters()
{
    return {QStringLiteral("*.png"),  QStringLiteral("*.jpg"),  QStringLiteral("*.jpeg"),
            QStringLiteral("*.webp"), QStringLiteral("*.bmp"),  QStringLiteral("*.avif"),
            QStringLiteral("*.jxl")};
}

QString WallpaperModel::toLocalPath(const QString &url)
{
    return url.startsWith(QLatin1String("file:")) ? QUrl(url).toLocalFile() : url;
}

void WallpaperModel::setFolders(const QStringList &folders)
{
    QStringList expanded;
    expanded.reserve(folders.size());
    for (const QString &folder : folders) {
        QString path = folder;
        if (path.startsWith(QLatin1Char('~')))
            path.replace(0, 1, QDir::homePath());
        expanded << QDir::cleanPath(toLocalPath(path));
    }
    if (expanded == m_folders)
        return;

    m_folders = expanded;
    emit foldersChanged();
    rewatch();
    refresh();
}

void WallpaperModel::setCurrentPath(const QString &path)
{
    const QString local = QDir::cleanPath(toLocalPath(path));
    if (local == m_currentPath)
        return;

    const int previous = indexOf(m_currentPath);
    m_currentPath = local;
    const int next = indexOf(m_currentPath);

    // Only the two affected tiles repaint their check badge.
    if (previous >= 0)
        emit dataChanged(index(previous), index(previous), {IsCurrentRole});
    if (next >= 0)
        emit dataChanged(index(next), index(next), {IsCurrentRole});

    emit currentPathChanged();
}

void WallpaperModel::rewatch()
{
    const QStringList watched = m_watcher.directories();
    if (!watched.isEmpty())
        m_watcher.removePaths(watched);
    for (const QString &folder : std::as_const(m_folders)) {
        if (QFileInfo::exists(folder))
            m_watcher.addPath(folder);
    }
}

void WallpaperModel::scheduleRescan()
{
    m_rescan.start();
}

void WallpaperModel::refresh()
{
    m_scanning = true;
    emit scanningChanged();

    QList<Entry> found;
    QSet<QString> seen; // the same folder listed twice must not double up

    for (const QString &folder : std::as_const(m_folders)) {
        QDir dir(folder);
        if (!dir.exists()) {
            qCDebug(lcWallpaper) << "skipping missing folder" << folder;
            continue;
        }

        const auto files = dir.entryInfoList(nameFilters(), QDir::Files | QDir::Readable);
        for (const QFileInfo &file : files) {
            const QString path = file.absoluteFilePath();
            if (seen.contains(path))
                continue;
            seen.insert(path);

            Entry entry;
            entry.path = path;
            entry.displayName = file.completeBaseName();
            entry.folder = folder;
            entry.size = file.size();
            entry.modified = file.lastModified();

            // Header-only read: no pixels are decoded here.
            QImageReader reader(path);
            const QSize size = reader.size();
            if (size.isValid())
                entry.resolution = QStringLiteral("%1 \u00d7 %2").arg(size.width()).arg(size.height());

            found << entry;
        }
    }

    // Numeric-aware sort, so wall2 comes before wall10 like a human expects.
    QCollator collator;
    collator.setNumericMode(true);
    collator.setCaseSensitivity(Qt::CaseInsensitive);
    std::sort(found.begin(), found.end(), [&collator](const Entry &a, const Entry &b) {
        return collator.compare(a.displayName, b.displayName) < 0;
    });

    beginResetModel();
    m_entries = std::move(found);
    endResetModel();

    m_scanning = false;
    emit scanningChanged();
    emit countChanged();

    qCDebug(lcWallpaper) << "found" << m_entries.size() << "wallpapers in"
                         << m_folders.size() << "folders";
}

int WallpaperModel::indexOf(const QString &path) const
{
    const QString local = QDir::cleanPath(toLocalPath(path));
    for (int i = 0; i < m_entries.size(); ++i) {
        if (m_entries.at(i).path == local)
            return i;
    }
    return -1;
}

int WallpaperModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_entries.size();
}

QVariant WallpaperModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_entries.size())
        return {};

    const Entry &entry = m_entries.at(index.row());
    switch (role) {
    case PathRole:
        return entry.path;
    case FileUrlRole:
        return QUrl::fromLocalFile(entry.path).toString();
    case ThumbUrlRole:
        // Empty until the shared cache has it; the tile shows a placeholder and
        // this row is re-emitted when thumbnailReady fires.
        return ThumbnailCache::global()->thumbnailFor(entry.path);
    case DisplayNameRole:
        return entry.displayName;
    case FolderRole:
        return entry.folder;
    case ResolutionRole:
        return entry.resolution;
    case FileSizeRole:
        return entry.size;
    case ModifiedRole:
        return entry.modified;
    case IsCurrentRole:
        return entry.path == m_currentPath;
    case ExtensionRole:
        return QFileInfo(entry.path).suffix().toLower();
    default:
        return {};
    }
}

QHash<int, QByteArray> WallpaperModel::roleNames() const
{
    return {
        {PathRole, "path"},
        {FileUrlRole, "fileUrl"},
        {ThumbUrlRole, "thumbUrl"},
        {DisplayNameRole, "displayName"},
        {FolderRole, "folder"},
        {ResolutionRole, "resolution"},
        {FileSizeRole, "fileSize"},
        {ModifiedRole, "modified"},
        {IsCurrentRole, "isCurrent"},
        {ExtensionRole, "extension"},
    };
}

bool WallpaperModel::applyWallpaper(const QString &path, const QString &output)
{
    const QString local = QDir::cleanPath(toLocalPath(path));
    if (local.isEmpty())
        return false;

    auto *store = SettingsStore::instance();
    const QVariant transVal = store->value(QStringLiteral("desktop.wallpaper.transition"));
    const QString transition = (transVal.isValid() && !transVal.toString().isEmpty()) ? transVal.toString() : QStringLiteral("fade");
    const QVariant transMsVal = store->value(QStringLiteral("desktop.wallpaper.transitionMs"));
    const int transitionMs = transMsVal.isValid() ? transMsVal.toInt() : 450;

    const bool swwwSuccess = applySwww(local, transition, transitionMs, output);

    if (output.isEmpty()) {
        SettingsController::global()->setValue(QStringLiteral("desktop.wallpaper.path"), local);
        SettingsController::global()->setValue(QStringLiteral("desktop.wallpaper.mode"), QStringLiteral("single"));
    } else {
        QVariantMap perMon = store->value(QStringLiteral("desktop.wallpaper.perMonitor")).toMap();
        perMon.insert(output, local);
        SettingsController::global()->setValue(QStringLiteral("desktop.wallpaper.perMonitor"), perMon);
        SettingsController::global()->setValue(QStringLiteral("desktop.wallpaper.mode"), QStringLiteral("perMonitor"));
    }

    setCurrentPath(local);

    // If dynamic accent source is active, extract palette
    const QString accentSource = store->value(QStringLiteral("appearance.accentSource")).toString();
    if (accentSource == QLatin1String("wallpaper")) {
        ColorPaletteModel::global()->generateFromWallpaper(local);
    }

    return swwwSuccess;
}

bool WallpaperModel::applySwww(const QString &path, const QString &transition, int transitionMs, const QString &output)
{
    // Primary: use the system wallpaper daemon script (mpvpaper / awww / swww)
    // Script: ~/.config/hypr/wallpaper-daemon/set-wallpaper.sh <workspace> <monitor> <path>
    const QString setWallpaperScript = QDir::homePath()
        + QStringLiteral("/.config/hypr/wallpaper-daemon/set-wallpaper.sh");

    if (QFile::exists(setWallpaperScript)) {
        // Resolve the actual active workspace on the selected output.
        QString monitor = output;
        QString workspace;
        QProcess hyprctl;
        hyprctl.start(QStringLiteral("hyprctl"), {QStringLiteral("monitors"), QStringLiteral("-j")});
        if (hyprctl.waitForFinished(1500) && hyprctl.exitCode() == 0) {
            const QJsonArray entries = QJsonDocument::fromJson(hyprctl.readAllStandardOutput()).array();
            for (const QJsonValue &entry : entries) {
                const QJsonObject item = entry.toObject();
                if ((!monitor.isEmpty() && item.value(QStringLiteral("name")).toString() == monitor)
                    || (monitor.isEmpty() && item.value(QStringLiteral("focused")).toBool())) {
                    monitor = item.value(QStringLiteral("name")).toString();
                    const QJsonObject active = item.value(QStringLiteral("activeWorkspace")).toObject();
                    const int id = active.value(QStringLiteral("id")).toInt();
                    const QString name = active.value(QStringLiteral("name")).toString();
                    if (id > 0)
                        workspace = QString::number(id);
                    else if (!name.isEmpty() && !name.startsWith(QStringLiteral("special:")))
                        workspace = QStringLiteral("name:") + name;
                    break;
                }
            }
        }
        if (monitor.isEmpty() || workspace.isEmpty()) {
            qCWarning(lcWallpaper) << "Cannot determine active monitor and workspace";
            return false;
        }

        const bool started = QProcess::startDetached(
            QStringLiteral("/bin/bash"),
            {setWallpaperScript, workspace, monitor, path});
        if (started) {
            qCInfo(lcWallpaper) << "applied wallpaper via set-wallpaper.sh:" << path << "monitor:" << monitor;
            return true;
        }
        qCWarning(lcWallpaper) << "set-wallpaper.sh failed to start";
    }

    // Fallback: try awww/swww directly
    const QString awwwBin = QStandardPaths::findExecutable(QStringLiteral("awww"));
    const QString swwwBin = QStandardPaths::findExecutable(QStringLiteral("swww"));
    const QString imgBin = awwwBin.isEmpty() ? swwwBin : awwwBin;
    if (imgBin.isEmpty()) {
        qCWarning(lcWallpaper) << "No wallpaper setter found (set-wallpaper.sh, awww, swww)";
        return false;
    }

    const QString effTransition = (transition.isEmpty() || transition == QLatin1String("none"))
                                      ? QStringLiteral("none")
                                      : transition;
    const double durationSec = qMax(0.0, transitionMs / 1000.0);

    QStringList arguments{QStringLiteral("img")};
    if (!output.isEmpty())
        arguments << QStringLiteral("--outputs") << output;
    arguments << QStringLiteral("--transition-type") << effTransition
              << QStringLiteral("--transition-duration") << QString::number(durationSec, 'f', 2)
              << path;

    const bool started = QProcess::startDetached(imgBin, arguments);
    if (!started)
        qCWarning(lcWallpaper) << "failed to start" << imgBin << "with args:" << arguments;
    else
        qCInfo(lcWallpaper) << "applied wallpaper via" << imgBin << ":" << path;
    return started;
}

void WallpaperModel::startSlideshow()
{
    SettingsController::global()->setValue(QStringLiteral("desktop.wallpaper.slideshow.enabled"), true);
    updateSlideshow();
}

void WallpaperModel::stopSlideshow()
{
    SettingsController::global()->setValue(QStringLiteral("desktop.wallpaper.slideshow.enabled"), false);
    updateSlideshow();
}

void WallpaperModel::updateSlideshow()
{
    auto *store = SettingsStore::instance();
    const bool enabled = store->value(QStringLiteral("desktop.wallpaper.slideshow.enabled")).toBool();
    const QString folder = store->value(QStringLiteral("desktop.wallpaper.slideshow.folder")).toString();
    const QVariant intervalVal = store->value(QStringLiteral("desktop.wallpaper.slideshow.intervalMinutes"));
    const int intervalMins = qMax(1, intervalVal.isValid() ? intervalVal.toInt() : 30);

    const bool wasActive = m_slideshowTimer.isActive();

    if (enabled && !folder.isEmpty() && QDir(folder).exists()) {
        const int intervalMs = intervalMins * 60 * 1000;
        if (m_slideshowTimer.interval() != intervalMs || !m_slideshowTimer.isActive()) {
            m_slideshowTimer.start(intervalMs);
            qCInfo(lcWallpaper) << "started wallpaper slideshow in" << folder << "every" << intervalMins << "minutes";
        }
    } else {
        if (m_slideshowTimer.isActive()) {
            m_slideshowTimer.stop();
            qCInfo(lcWallpaper) << "stopped wallpaper slideshow";
        }
    }

    if (wasActive != m_slideshowTimer.isActive()) {
        emit slideshowActiveChanged();
    }
}

void WallpaperModel::triggerSlideshowStep()
{
    nextSlideshowWallpaper();
}

void WallpaperModel::nextSlideshowWallpaper()
{
    auto *store = SettingsStore::instance();
    const QString folder = store->value(QStringLiteral("desktop.wallpaper.slideshow.folder")).toString();
    const QVariant shuffleVal = store->value(QStringLiteral("desktop.wallpaper.slideshow.shuffle"));
    const bool shuffle = shuffleVal.isValid() ? shuffleVal.toBool() : true;

    if (folder.isEmpty())
        return;

    QDir dir(folder);
    if (!dir.exists())
        return;

    const auto files = dir.entryInfoList(nameFilters(), QDir::Files | QDir::Readable);
    if (files.isEmpty())
        return;

    QString nextPath;
    if (files.size() == 1) {
        nextPath = files.first().absoluteFilePath();
    } else if (shuffle) {
        int idx = QRandomGenerator::global()->bounded(files.size());
        if (files.at(idx).absoluteFilePath() == m_currentPath) {
            idx = (idx + 1) % files.size();
        }
        nextPath = files.at(idx).absoluteFilePath();
    } else {
        int currentIdx = -1;
        for (int i = 0; i < files.size(); ++i) {
            if (files.at(i).absoluteFilePath() == m_currentPath) {
                currentIdx = i;
                break;
            }
        }
        const int nextIdx = (currentIdx + 1) % files.size();
        nextPath = files.at(nextIdx).absoluteFilePath();
    }

    if (!nextPath.isEmpty()) {
        applyWallpaper(nextPath);
    }
}

} // namespace gf
