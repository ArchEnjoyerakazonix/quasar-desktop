#include "ThumbnailCache.h"

#include "Paths.h"

#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QImage>
#include <QImageReader>
#include <QLoggingCategory>
#include <QRunnable>
#include <QSaveFile>
#include <QThread>
#include <QUrl>

namespace gf {

Q_LOGGING_CATEGORY(lcThumbs, "quasar.thumbs")

namespace {
constexpr int kLongEdge = 480;   // must match the Quickshell side
constexpr int kQuality = 82;

QString cacheKey(const QFileInfo &info)
{
    const QByteArray material = info.absoluteFilePath().toUtf8() + '\0'
        + QByteArray::number(info.lastModified().toMSecsSinceEpoch()) + '\0'
        + QByteArray::number(info.size());
    return QString::fromLatin1(
        QCryptographicHash::hash(material, QCryptographicHash::Sha1).toHex());
}
} // namespace

/**
 * One decode on the pool. Deliberately a QRunnable and not a QtConcurrent call:
 * we want an explicit bounded pool so opening a folder of 800 wallpapers cannot
 * saturate every core and starve the UI thread.
 */
class ThumbnailJob : public QObject, public QRunnable
{
    Q_OBJECT

public:
    ThumbnailJob(QString source, QString target)
        : m_source(std::move(source))
        , m_target(std::move(target))
    {
        setAutoDelete(true);
    }

    void run() override
    {
        emit finished(m_source, m_target, generate());
    }

signals:
    void finished(const QString &source, const QString &target, bool ok);

private:
    bool generate() const
    {
        QImageReader reader(m_source);
        reader.setAutoTransform(true); // honour EXIF orientation
        const QSize full = reader.size();
        if (!full.isValid())
            return false;

        // Scaled decode: for JPEG this lets the plugin skip most of the image
        // instead of us loading 40 MP and throwing it away.
        if (full.width() > kLongEdge || full.height() > kLongEdge)
            reader.setScaledSize(full.scaled(kLongEdge, kLongEdge, Qt::KeepAspectRatio));

        const QImage image = reader.read();
        if (image.isNull())
            return false;

        // Atomic, because Quickshell may be reading this exact path right now.
        QSaveFile out(m_target);
        if (!out.open(QIODevice::WriteOnly))
            return false;
        if (!image.save(&out, "JPG", kQuality))
            return false;
        return out.commit();
    }

    QString m_source;
    QString m_target;
};

ThumbnailCache::ThumbnailCache(QObject *parent)
    : QObject(parent)
{
    // Leave one core for the render thread; a settings window must stay fluid
    // while it is indexing a wallpaper folder.
    m_pool.setMaxThreadCount(qMax(1, QThread::idealThreadCount() - 1));
    paths::ensureDir(paths::thumbnailCacheDir());
}

ThumbnailCache::~ThumbnailCache()
{
    m_pool.waitForDone(2000);
}

ThumbnailCache *ThumbnailCache::global()
{
    static ThumbnailCache instance;
    return &instance;
}

ThumbnailCache *ThumbnailCache::create(QQmlEngine *, QJSEngine *)
{
    auto *cache = global();
    QQmlEngine::setObjectOwnership(cache, QQmlEngine::CppOwnership);
    return cache;
}

QString ThumbnailCache::cachePathFor(const QString &imagePath) const
{
    const QFileInfo info(imagePath);
    if (!info.exists())
        return {};
    return paths::thumbnailCacheDir() + QLatin1Char('/') + cacheKey(info)
        + QStringLiteral("@%1.jpg").arg(kLongEdge);
}

QString ThumbnailCache::thumbnailFor(const QString &imagePath)
{
    const QString local = imagePath.startsWith(QLatin1String("file:"))
        ? QUrl(imagePath).toLocalFile()
        : imagePath;

    const QString target = cachePathFor(local);
    if (target.isEmpty() || m_failed.contains(local))
        return {};

    if (QFileInfo::exists(target))
        return QUrl::fromLocalFile(target).toString();

    if (!m_inFlight.contains(local)) {
        m_inFlight.insert(local);
        emit pendingChanged();

        auto *job = new ThumbnailJob(local, target);
        connect(job, &ThumbnailJob::finished, this, &ThumbnailCache::onJobFinished,
                Qt::QueuedConnection);
        m_pool.start(job);
    }
    return {};
}

void ThumbnailCache::onJobFinished(const QString &imagePath, const QString &thumbPath, bool ok)
{
    m_inFlight.remove(imagePath);
    emit pendingChanged();

    if (ok) {
        emit thumbnailReady(imagePath, QUrl::fromLocalFile(thumbPath).toString());
    } else {
        qCWarning(lcThumbs) << "could not thumbnail" << imagePath;
        m_failed.insert(imagePath);
        emit thumbnailFailed(imagePath);
    }
}

int ThumbnailCache::sweep(int olderThanDays)
{
    QDir dir(paths::thumbnailCacheDir());
    if (!dir.exists())
        return 0;

    const QDateTime cutoff = QDateTime::currentDateTime().addDays(-qMax(1, olderThanDays));
    int removed = 0;
    const auto entries = dir.entryInfoList({QStringLiteral("*.jpg")}, QDir::Files);
    for (const QFileInfo &entry : entries) {
        // lastRead, not lastModified: a wallpaper you still use every day keeps
        // its thumbnail even though the file was written months ago.
        if (entry.lastRead() < cutoff && QFile::remove(entry.absoluteFilePath()))
            ++removed;
    }
    if (removed > 0)
        qCInfo(lcThumbs) << "swept" << removed << "stale thumbnails";
    return removed;
}

void ThumbnailCache::clear()
{
    QDir dir(paths::thumbnailCacheDir());
    const auto entries = dir.entryInfoList({QStringLiteral("*.jpg")}, QDir::Files);
    for (const QFileInfo &entry : entries)
        QFile::remove(entry.absoluteFilePath());
    m_failed.clear();
    qCInfo(lcThumbs) << "cleared" << entries.size() << "thumbnails";
}

} // namespace gf

#include "ThumbnailCache.moc"
