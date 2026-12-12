#include "RawConfigModel.h"
#include "SettingsStore.h"

#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonParseError>
#include <QLoggingCategory>

Q_LOGGING_CATEGORY(lcRawCfg, "quasar.rawconfig")

namespace gf {

static RawConfigModel *s_rawInstance = nullptr;

RawConfigModel::RawConfigModel(QObject *parent)
    : QObject(parent)
    , m_store(SettingsStore::instance())
{
    s_rawInstance = this;
    reload();
}

RawConfigModel *RawConfigModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

RawConfigModel *RawConfigModel::global()
{
    if (!s_rawInstance)
        s_rawInstance = new RawConfigModel();
    return s_rawInstance;
}

void RawConfigModel::reload()
{
    if (m_store) {
        const QJsonDocument userDoc(m_store->userLayer());
        m_rawUserJson = QString::fromUtf8(userDoc.toJson(QJsonDocument::Indented));
        m_committedUserJson = m_rawUserJson;

        const QJsonDocument effDoc(m_store->effective());
        m_effectiveJson = QString::fromUtf8(effDoc.toJson(QJsonDocument::Indented));

        m_vendorJson = QStringLiteral("{\n  \"$schema\": \"quasar-schema-v1.json\",\n  \"defaults\": \"built-in vendor layer\"\n}\n");

        m_isDirty = false;
        m_isValidJson = true;
        m_validationError.clear();

        emit rawUserJsonChanged();
        emit effectiveJsonChanged();
        emit dirtyChanged();
        emit validationChanged();
    }
}

void RawConfigModel::refresh()
{
    reload();
}

void RawConfigModel::setRawUserJson(const QString &text)
{
    if (m_rawUserJson != text) {
        m_rawUserJson = text;
        m_isDirty = (m_rawUserJson != m_committedUserJson);
        emit rawUserJsonChanged();
        emit dirtyChanged();
        validateInput();
    }
}

void RawConfigModel::validateInput()
{
    QJsonParseError err;
    const QJsonDocument doc = QJsonDocument::fromJson(m_rawUserJson.toUtf8(), &err);
    if (err.error != QJsonParseError::NoError) {
        m_isValidJson = false;
        m_validationError = QStringLiteral("JSON Parse Error: %1 (offset: %2)").arg(err.errorString()).arg(err.offset);
    } else if (!doc.isObject()) {
        m_isValidJson = false;
        m_validationError = QStringLiteral("Root configuration must be a JSON Object.");
    } else {
        m_isValidJson = true;
        m_validationError.clear();
    }
    emit validationChanged();
}

bool RawConfigModel::commitChanges()
{
    validateInput();
    if (!m_isValidJson) {
        emit commitFinished(false, m_validationError);
        return false;
    }

    const QJsonDocument doc = QJsonDocument::fromJson(m_rawUserJson.toUtf8());
    const QVariantMap patch = doc.object().toVariantMap();

    QString error;
    if (m_store && m_store->setMany(patch, SettingsStore::Origin::Ui, &error)) {
        m_committedUserJson = m_rawUserJson;
        m_isDirty = false;
        emit dirtyChanged();
        emit commitFinished(true, QStringLiteral("Configuration saved and applied"));
        reload();
        return true;
    } else {
        emit commitFinished(false, error.isEmpty() ? QStringLiteral("Failed to commit settings") : error);
        return false;
    }
}

void RawConfigModel::revertChanges()
{
    m_rawUserJson = m_committedUserJson;
    m_isDirty = false;
    emit rawUserJsonChanged();
    emit dirtyChanged();
    validateInput();
}

} // namespace gf
