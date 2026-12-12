#include "SettingsValue.h"

#include "SettingsController.h"

SettingsValue::SettingsValue(QObject *parent)
    : QObject(parent)
{
    connect(SettingsController::global(), &SettingsController::valueChanged, this,
            [this](const QString &path, const QVariant &) {
                if (path == m_path)
                    emit valueChanged();
            });
}

void SettingsValue::setPath(const QString &path)
{
    if (m_path == path)
        return;
    m_path = path;
    emit pathChanged();
    emit valueChanged();
}

QVariant SettingsValue::value() const
{
    return m_path.isEmpty() ? QVariant() : SettingsController::global()->value(m_path);
}

void SettingsValue::setValue(const QVariant &value)
{
    if (m_path.isEmpty() || value == this->value())
        return;
    SettingsController::global()->setValue(m_path, value, m_label, m_silent);
}

QVariant SettingsValue::defaultValue() const
{
    return m_path.isEmpty() ? QVariant() : SettingsController::global()->defaultValue(m_path);
}

bool SettingsValue::isDefault() const
{
    return m_path.isEmpty() || SettingsController::global()->isDefault(m_path);
}

void SettingsValue::setSilent(bool silent)
{
    if (m_silent == silent)
        return;
    m_silent = silent;
    emit silentChanged();
}

void SettingsValue::setLabel(const QString &label)
{
    if (m_label == label)
        return;
    m_label = label;
    emit labelChanged();
}

void SettingsValue::reset()
{
    if (!m_path.isEmpty())
        SettingsController::global()->reset(m_path);
}
