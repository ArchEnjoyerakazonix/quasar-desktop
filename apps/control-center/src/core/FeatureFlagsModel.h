#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>

namespace gf {

class SettingsStore;

struct FeatureFlagDescriptor {
    QString id;
    QString title;
    QString description;
    QString maturity; // "experimental", "preview", "deprecated"
    bool supported = true;
    bool enabled = false;
    bool requiresRestart = false;
    QString warning;
};

class FeatureFlagsModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QVariantList flags READ flags NOTIFY flagsChanged)

public:
    explicit FeatureFlagsModel(QObject *parent = nullptr);

    static FeatureFlagsModel *create(QQmlEngine *, QJSEngine *);
    static FeatureFlagsModel *global();

    QVariantList flags() const { return m_flags; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void setFlagEnabled(const QString &flagId, bool enabled);

signals:
    void flagsChanged();

private:
    void loadFlags();

    QVariantList m_flags;
    SettingsStore *m_store = nullptr;
};

} // namespace gf
