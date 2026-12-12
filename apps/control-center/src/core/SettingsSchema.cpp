#include "SettingsSchema.h"

#include "JsonUtils.h"
#include "Paths.h"

#include <QJsonArray>
#include <QLoggingCategory>

#include <cmath>

Q_LOGGING_CATEGORY(lcSchema, "quasar.schema")

#include <QJSValue>

namespace gf {
namespace {

QString typeOf(const QJsonValue &value)
{
    switch (value.type()) {
    case QJsonValue::Bool:   return QStringLiteral("bool");
    case QJsonValue::Double: {
        const double d = value.toDouble();
        return qFuzzyCompare(d, std::trunc(d)) ? QStringLiteral("int") : QStringLiteral("double");
    }
    case QJsonValue::String: return QStringLiteral("string");
    case QJsonValue::Array:  return QStringLiteral("array");
    case QJsonValue::Object: return QStringLiteral("object");
    default:                 return QStringLiteral("null");
    }
}

} // namespace

const SettingsSchema &SettingsSchema::instance()
{
    static const SettingsSchema schema;
    return schema;
}

SettingsSchema::SettingsSchema()
{
    QString error;
    m_defaults = json::readFile(paths::vendorDefaultsFile(), &error);
    if (m_defaults.isEmpty()) {
        qCWarning(lcSchema) << "vendor defaults unusable:" << error << "-- falling back to builtin";
        m_defaults = json::readFile(paths::builtinDefaultsResource(), &error);
    }
    m_version = static_cast<quint32>(m_defaults.value(QStringLiteral("schemaVersion")).toInt(1));

    indexDefaults(m_defaults, QString());

    const QJsonObject constraints =
        json::readFile(QStringLiteral(":/qt/qml/Quasar/Core/data/schema.json"), &error);
    if (constraints.isEmpty())
        qCWarning(lcSchema) << "no constraint table:" << error;
    else
        applyConstraints(constraints);

    qCInfo(lcSchema) << "schema v" << m_version << "with" << m_entries.size() << "settable keys";
}

void SettingsSchema::indexDefaults(const QJsonObject &node, const QString &prefix)
{
    for (auto it = node.constBegin(); it != node.constEnd(); ++it) {
        const QString path = prefix.isEmpty() ? it.key() : prefix + QLatin1Char('.') + it.key();

        // Bookkeeping keys are not user settings.
        if (prefix.isEmpty()
            && (it.key() == QLatin1String("$schema") || it.key() == QLatin1String("schemaVersion")
                || it.key() == QLatin1String("revision") || it.key() == QLatin1String("meta")))
            continue;

        if (it.value().isObject()) {
            if (it.value().toObject().isEmpty()) {
                SchemaEntry entry;
                entry.path         = path;
                entry.type         = QStringLiteral("object");
                entry.defaultValue = it.value().toVariant();
                m_entries.insert(path, entry);
            } else {
                indexDefaults(it.value().toObject(), path);
            }
            continue;
        }

        SchemaEntry entry;
        entry.path         = path;
        entry.type         = typeOf(it.value());
        entry.defaultValue = it.value().toVariant();
        m_entries.insert(path, entry);
    }
}

void SettingsSchema::applyConstraints(const QJsonObject &constraints)
{
    const QJsonObject keys = constraints.value(QStringLiteral("keys")).toObject();
    for (auto it = keys.constBegin(); it != keys.constEnd(); ++it) {
        const QJsonObject meta = it.value().toObject();

        auto found = m_entries.find(it.key());
        if (found == m_entries.end()) {
            qCWarning(lcSchema) << "constraint for unknown key" << it.key();
            continue;
        }

        SchemaEntry &entry = *found;
        if (meta.contains(QStringLiteral("type"))) {
            QString t = meta.value(QStringLiteral("type")).toString();
            if (t == QLatin1String("boolean"))
                t = QStringLiteral("bool");
            else if (t == QLatin1String("integer"))
                t = QStringLiteral("int");
            entry.type = t;
        }
        if (meta.contains(QStringLiteral("min")) || meta.contains(QStringLiteral("max"))) {
            entry.hasRange = true;
            entry.minimum  = meta.value(QStringLiteral("min")).toDouble(-1e12);
            entry.maximum  = meta.value(QStringLiteral("max")).toDouble(1e12);
            if (!qFuzzyCompare(entry.minimum, std::trunc(entry.minimum))
                || !qFuzzyCompare(entry.maximum, std::trunc(entry.maximum))) {
                if (entry.type == QLatin1String("int"))
                    entry.type = QStringLiteral("double");
            }
        }
        for (const QJsonValue &v : meta.value(QStringLiteral("enum")).toArray())
            entry.allowed << v.toString();
        for (const QJsonValue &v : meta.value(QStringLiteral("keywords")).toArray())
            entry.keywords << v.toString();
        entry.title        = meta.value(QStringLiteral("title")).toString();
        entry.backend      = meta.value(QStringLiteral("backend")).toString();
        entry.needsRestart = meta.value(QStringLiteral("needsRestart")).toBool(false);
        entry.privileged   = meta.value(QStringLiteral("privileged")).toBool(false);
    }
}

const SchemaEntry *SettingsSchema::entry(const QString &path) const
{
    const auto it = m_entries.constFind(path);
    return it == m_entries.constEnd() ? nullptr : &(*it);
}

QJsonValue SettingsSchema::coerce(const QString &path, const QVariant &value, QString *error) const
{
    const SchemaEntry *e = entry(path);
    if (!e) {
        if (error)
            *error = QStringLiteral("unknown setting '%1'").arg(path);
        return QJsonValue(QJsonValue::Undefined);
    }

    QVariant val = value;
    if (val.userType() == qMetaTypeId<QJSValue>() || QString::fromLatin1(val.typeName()) == QLatin1String("QJSValue")) {
        val = val.value<QJSValue>().toVariant();
    }

    if (e->type == QLatin1String("bool") || e->type == QLatin1String("boolean")) {
        if (!val.canConvert<bool>()) {
            if (error)
                *error = QStringLiteral("'%1' expects a boolean").arg(path);
            return QJsonValue(QJsonValue::Undefined);
        }
        return QJsonValue(val.toBool());
    }

    if (e->type == QLatin1String("int") || e->type == QLatin1String("integer") || e->type == QLatin1String("double")) {
        bool ok = false;
        double number = val.toDouble(&ok);
        if (!ok) {
            if (error)
                *error = QStringLiteral("'%1' expects a number").arg(path);
            return QJsonValue(QJsonValue::Undefined);
        }
        if (e->hasRange)
            number = qBound(e->minimum, number, e->maximum);
        if (e->type == QLatin1String("int") || e->type == QLatin1String("integer"))
            number = std::round(number);
        return QJsonValue(number);
    }

    if (e->type == QLatin1String("string")) {
        const QString text = val.toString();
        if (!e->allowed.isEmpty() && !e->allowed.contains(text)) {
            if (error)
                *error = QStringLiteral("'%1' must be one of: %2").arg(path, e->allowed.join(QStringLiteral(", ")));
            return QJsonValue(QJsonValue::Undefined);
        }
        return QJsonValue(text);
    }

    // Arrays and objects are passed through after a shape check.
    const QJsonValue converted = QJsonValue::fromVariant(val);
    if (typeOf(converted) != e->type) {
        if (error)
            *error = QStringLiteral("'%1' expects %2").arg(path, e->type);
        return QJsonValue(QJsonValue::Undefined);
    }
    return converted;
}

QJsonObject SettingsSchema::prune(const QJsonObject &tree, QStringList *removed) const
{
    QJsonObject result;
    for (const QString &path : json::leafPaths(tree)) {
        if (path.startsWith(QLatin1String("meta.")) || path == QLatin1String("schemaVersion")
            || path == QLatin1String("revision") || path == QLatin1String("$schema")) {
            json::setValueAt(result, path, json::valueAt(tree, path));
            continue;
        }
        if (!contains(path)) {
            bool parentIsObject = false;
            int dotIdx = path.lastIndexOf(QLatin1Char('.'));
            while (dotIdx > 0) {
                const QString parentPath = path.left(dotIdx);
                const SchemaEntry *parentEntry = entry(parentPath);
                if (parentEntry && parentEntry->type == QLatin1String("object")) {
                    parentIsObject = true;
                    break;
                }
                dotIdx = parentPath.lastIndexOf(QLatin1Char('.'));
            }
            if (!parentIsObject) {
                if (removed)
                    *removed << path;
                continue;
            }
        }
        json::setValueAt(result, path, json::valueAt(tree, path));
    }
    return result;
}

} // namespace gf
