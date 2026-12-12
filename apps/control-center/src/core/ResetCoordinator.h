#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>

namespace gf {

class SettingsStore;

struct ResetTarget {
    QString id;
    QString title;
    QString scope;       // "Quasar-owned", "System / Network", "Compositor Cache"
    QString riskLevel;   // "Low", "Medium", "High"
    QString description;
    bool privilegeRequired;
};

class ResetCoordinator : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QVariantList resetTargets READ resetTargets CONSTANT)

public:
    explicit ResetCoordinator(QObject *parent = nullptr);

    static ResetCoordinator *create(QQmlEngine *, QJSEngine *);
    static ResetCoordinator *global();

    QVariantList resetTargets() const { return m_targets; }

    Q_INVOKABLE void resetSection(const QString &targetId);
    Q_INVOKABLE void resetAllQuasarPreferences();

signals:
    void resetFinished(bool success, const QString &message);

private:
    void populateTargets();

    QVariantList m_targets;
    SettingsStore *m_store = nullptr;
};

} // namespace gf
