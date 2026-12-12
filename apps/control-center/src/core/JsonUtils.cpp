#include "JsonUtils.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonParseError>
#include <QSaveFile>
#include <QSet>

#include <fcntl.h>
#include <unistd.h>

namespace gf::json {

QJsonObject deepMerge(const QJsonObject &base, const QJsonObject &overlay)
{
    QJsonObject result = base;
    for (auto it = overlay.constBegin(); it != overlay.constEnd(); ++it) {
        const QJsonValue incoming = it.value();
        const QJsonValue existing = result.value(it.key());
        if (incoming.isObject() && existing.isObject())
            result.insert(it.key(), deepMerge(existing.toObject(), incoming.toObject()));
        else
            result.insert(it.key(), incoming);
    }
    return result;
}

QJsonValue valueAt(const QJsonObject &root, const QString &path)
{
    const QStringList parts = path.split(QLatin1Char('.'), Qt::SkipEmptyParts);
    if (parts.isEmpty())
        return QJsonValue(QJsonValue::Undefined);

    QJsonValue current = root;
    for (const QString &part : parts) {
        if (!current.isObject())
            return QJsonValue(QJsonValue::Undefined);
        current = current.toObject().value(part);
        if (current.isUndefined())
            return current;
    }
    return current;
}

bool setValueAt(QJsonObject &root, const QString &path, const QJsonValue &value)
{
    const QStringList parts = path.split(QLatin1Char('.'), Qt::SkipEmptyParts);
    if (parts.isEmpty())
        return false;

    if (parts.size() == 1) {
        root.insert(parts.first(), value);
        return true;
    }

    const QString head = parts.first();
    const QJsonValue existing = root.value(head);
    if (!existing.isUndefined() && !existing.isObject() && !existing.isNull())
        return false;

    QJsonObject child = existing.toObject();
    if (!setValueAt(child, parts.mid(1).join(QLatin1Char('.')), value))
        return false;

    root.insert(head, child);
    return true;
}

bool removeAt(QJsonObject &root, const QString &path)
{
    const QStringList parts = path.split(QLatin1Char('.'), Qt::SkipEmptyParts);
    if (parts.isEmpty())
        return false;

    if (parts.size() == 1)
        return root.remove(parts.first()), true;

    const QString head = parts.first();
    if (!root.value(head).isObject())
        return false;

    QJsonObject child = root.value(head).toObject();
    if (!removeAt(child, parts.mid(1).join(QLatin1Char('.'))))
        return false;

    if (child.isEmpty())
        root.remove(head);
    else
        root.insert(head, child);
    return true;
}

QStringList leafPaths(const QJsonObject &root, const QString &prefix)
{
    QStringList paths;
    for (auto it = root.constBegin(); it != root.constEnd(); ++it) {
        const QString path = prefix.isEmpty() ? it.key() : prefix + QLatin1Char('.') + it.key();
        if (it.value().isObject())
            paths += leafPaths(it.value().toObject(), path);
        else
            paths += path;
    }
    return paths;
}

QVariantMap flatten(const QJsonObject &root, const QString &prefix)
{
    QVariantMap flat;
    for (auto it = root.constBegin(); it != root.constEnd(); ++it) {
        const QString path = prefix.isEmpty() ? it.key() : prefix + QLatin1Char('.') + it.key();
        if (it.value().isObject()) {
            const QVariantMap nested = flatten(it.value().toObject(), path);
            for (auto n = nested.constBegin(); n != nested.constEnd(); ++n)
                flat.insert(n.key(), n.value());
        } else {
            flat.insert(path, it.value().toVariant());
        }
    }
    return flat;
}

QVariantMap diff(const QJsonObject &before, const QJsonObject &after)
{
    const QVariantMap a = flatten(before);
    const QVariantMap b = flatten(after);

    QSet<QString> keys;
    keys.reserve(a.size() + b.size());
    for (auto it = a.constBegin(); it != a.constEnd(); ++it)
        keys.insert(it.key());
    for (auto it = b.constBegin(); it != b.constEnd(); ++it)
        keys.insert(it.key());

    QVariantMap patch;
    for (const QString &key : keys) {
        const QVariant lhs = a.value(key);
        const QVariant rhs = b.value(key);
        if (lhs != rhs)
            patch.insert(key, rhs);   // an invalid QVariant means "removed"
    }
    return patch;
}

QString commonSection(const QStringList &paths)
{
    if (paths.isEmpty())
        return {};

    QStringList common = paths.first().split(QLatin1Char('.'), Qt::SkipEmptyParts);
    common.removeLast();   // drop the leaf key

    for (const QString &path : paths) {
        QStringList parts = path.split(QLatin1Char('.'), Qt::SkipEmptyParts);
        parts.removeLast();
        int keep = 0;
        while (keep < common.size() && keep < parts.size() && common.at(keep) == parts.at(keep))
            ++keep;
        common = common.mid(0, keep);
        if (common.isEmpty())
            break;
    }
    return common.join(QLatin1Char('.'));
}

QJsonObject readFile(const QString &path, QString *error)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        if (error)
            *error = QStringLiteral("cannot open %1: %2").arg(path, file.errorString());
        return {};
    }

    QJsonParseError parseError{};
    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll(), &parseError);
    if (parseError.error != QJsonParseError::NoError) {
        if (error)
            *error = QStringLiteral("%1 is not valid JSON at offset %2: %3")
                         .arg(path)
                         .arg(parseError.offset)
                         .arg(parseError.errorString());
        return {};
    }
    if (!doc.isObject()) {
        if (error)
            *error = QStringLiteral("%1 does not contain a JSON object").arg(path);
        return {};
    }
    return doc.object();
}

bool writeFileAtomically(const QString &path, const QJsonObject &object, QString *error)
{
    const QFileInfo info(path);
    QDir().mkpath(info.absolutePath());

    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        if (error)
            *error = QStringLiteral("cannot write %1: %2").arg(path, file.errorString());
        return false;
    }

    file.write(QJsonDocument(object).toJson(QJsonDocument::Indented));

    // QSaveFile::commit() flushes and renames atomically over the target.
    if (!file.commit()) {
        if (error)
            *error = QStringLiteral("cannot commit %1: %2").arg(path, file.errorString());
        return false;
    }

    // Durability: the rename itself must reach the disk, otherwise a power cut
    // right here can still lose the whole file on some filesystems.
    const QByteArray dirPath = QFile::encodeName(info.absolutePath());
    const int dirFd = ::open(dirPath.constData(), O_RDONLY | O_DIRECTORY);
    if (dirFd >= 0) {
        ::fsync(dirFd);
        ::close(dirFd);
    }
    return true;
}

} // namespace gf::json
