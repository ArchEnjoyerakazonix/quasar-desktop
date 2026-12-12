#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QSet>
#include <QString>
#include <QThreadPool>

namespace gf {

/**
 * Wallpaper thumbnails, cached in ~/.cache/quasar/thumbs and SHARED with
 * Quickshell (approved). The contract both sides implement:
 *
 *   key      = sha1(absolutePath + '\0' + mtimeMsecs + '\0' + sizeBytes)
 *   filename = <key>@480.jpg          (480 px long edge, JPEG q82)
 *   writes   = QSaveFile temp + atomic rename
 *
 * Because the key includes mtime and size, a re-saved wallpaper produces a new
 * entry instead of a stale hit, and neither process ever has to invalidate the
 * other's work. Whoever gets there first pays the decode cost; the other one
 * gets a warm cache for free.
 */
class ThumbnailCache : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Thumbs)
    QML_SINGLETON

    Q_PROPERTY(int pending READ pending NOTIFY pendingChanged)

public:
    explicit ThumbnailCache(QObject *parent = nullptr);
    ~ThumbnailCache() override;

    static ThumbnailCache *global();
    static ThumbnailCache *create(QQmlEngine *, QJSEngine *);

    /**
     * Returns a file:// URL for the thumbnail of @p imagePath, or an empty
     * string when it does not exist yet. In that case a job is queued and
     * thumbnailReady() fires when it lands, so the gallery paints instantly
     * and fills in rather than blocking on decodes.
     */
    Q_INVOKABLE QString thumbnailFor(const QString &imagePath);

    /** Absolute on-disk path of the (possibly not yet generated) thumbnail. */
    Q_INVOKABLE QString cachePathFor(const QString &imagePath) const;

    /** Deletes entries not read for @p olderThanDays. Returns the file count. */
    Q_INVOKABLE int sweep(int olderThanDays = 30);

    /** Empties the shared cache. Quickshell simply regenerates what it needs. */
    Q_INVOKABLE void clear();

    int pending() const { return m_inFlight.size(); }

signals:
    void thumbnailReady(const QString &imagePath, const QString &thumbUrl);
    void thumbnailFailed(const QString &imagePath);
    void pendingChanged();

private:
    void onJobFinished(const QString &imagePath, const QString &thumbPath, bool ok);

    QThreadPool m_pool;
    QSet<QString> m_inFlight;
    // Broken or unsupported files are remembered so a scrolling gallery does
    // not re-queue the same failure on every delegate rebind.
    QSet<QString> m_failed;
};

} // namespace gf
