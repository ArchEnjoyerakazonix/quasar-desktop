#pragma once

#include <QAbstractListModel>
#include <QDateTime>
#include <QFileSystemWatcher>
#include <QQmlEngine>
#include <QStringList>
#include <QTimer>

namespace gf {

/**
 * Flat list of wallpapers found in the configured folders.
 *
 * Instantiable from QML (one model per page, bound to
 * desktop.wallpaper.folders) rather than a singleton, so the slideshow picker
 * and the gallery can scan different folders at the same time.
 *
 * Thumbnails are resolved lazily through the shared ThumbnailCache; the model
 * only stores paths and header-only metadata, so scanning a large folder costs
 * a stat and a few bytes per file, not a decode.
 */
class WallpaperModel : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QStringList folders READ folders WRITE setFolders NOTIFY foldersChanged)
    Q_PROPERTY(QString currentPath READ currentPath WRITE setCurrentPath NOTIFY currentPathChanged)
    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)
    Q_PROPERTY(bool scanning READ scanning NOTIFY scanningChanged)
    Q_PROPERTY(bool slideshowActive READ isSlideshowActive NOTIFY slideshowActiveChanged)

public:
    enum Roles {
        PathRole = Qt::UserRole + 1,
        FileUrlRole,
        ThumbUrlRole,
        DisplayNameRole,
        FolderRole,
        ResolutionRole,
        FileSizeRole,
        ModifiedRole,
        IsCurrentRole,
        ExtensionRole,
    };
    Q_ENUM(Roles)

    explicit WallpaperModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    QStringList folders() const { return m_folders; }
    void setFolders(const QStringList &folders);

    QString currentPath() const { return m_currentPath; }
    void setCurrentPath(const QString &path);

    bool scanning() const { return m_scanning; }
    bool isSlideshowActive() const { return m_slideshowTimer.isActive(); }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE int indexOf(const QString &path) const;
    /** Convenience for QML dialogs, which hand back file:// URLs. */
    Q_INVOKABLE static QString toLocalPath(const QString &url);
    Q_INVOKABLE static QStringList nameFilters();

    /** Applies wallpaper live via swww and updates settings */
    Q_INVOKABLE bool applyWallpaper(const QString &path, const QString &output = QString());
    /** Slideshow triggers */
    Q_INVOKABLE void startSlideshow();
    Q_INVOKABLE void stopSlideshow();
    Q_INVOKABLE void nextSlideshowWallpaper();

    /** Static helper to run swww img with parameterized arguments */
    Q_INVOKABLE static bool applySwww(const QString &path, const QString &transition = QStringLiteral("fade"), int transitionMs = 450, const QString &output = QString());

signals:
    void foldersChanged();
    void currentPathChanged();
    void countChanged();
    void scanningChanged();
    void slideshowActiveChanged();

private slots:
    void updateSlideshow();
    void triggerSlideshowStep();

private:
    struct Entry {
        QString path;
        QString displayName;
        QString folder;
        QString resolution;
        qint64 size = 0;
        QDateTime modified;
    };

    void rewatch();
    void scheduleRescan();

    QStringList m_folders;
    QString m_currentPath;
    QList<Entry> m_entries;
    QFileSystemWatcher m_watcher;
    QTimer m_rescan;
    QTimer m_slideshowTimer;
    bool m_scanning = false;
};

} // namespace gf
