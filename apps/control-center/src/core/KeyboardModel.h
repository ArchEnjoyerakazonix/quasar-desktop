#pragma once

#include <QAbstractListModel>
#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>

namespace gf {

class SettingsStore;

/**
 * XkbLayoutCatalog — Parsed representation of XKB definitions (read-only).
 */
struct XkbLayoutItem {
    QString code;        // e.g. "us", "ru"
    QString name;        // e.g. "English (US)", "Russian"
    QString variant;     // e.g. "", "custom_ru"
};

/**
 * KeyboardModel — Domain Model managing layouts, typing parameters, switch keys, and repeat rates.
 * Conforms to I1, I2, I6, I9, I12, I15.
 */
class KeyboardModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QString activeLayoutsString READ activeLayoutsString NOTIFY layoutsChanged)
    Q_PROPERTY(QVariantList activeLayouts READ activeLayouts NOTIFY layoutsChanged)
    Q_PROPERTY(QVariantList catalogLayouts READ catalogLayouts CONSTANT)
    Q_PROPERTY(QString switchOption READ switchOption WRITE setSwitchOption NOTIFY switchOptionChanged)
    Q_PROPERTY(int repeatRate READ repeatRate WRITE setRepeatRate NOTIFY repeatParamsChanged)
    Q_PROPERTY(int repeatDelay READ repeatDelay WRITE setRepeatDelay NOTIFY repeatParamsChanged)
    Q_PROPERTY(bool numlockOnBoot READ numlockOnBoot WRITE setNumlockOnBoot NOTIFY numlockChanged)

public:
    explicit KeyboardModel(QObject *parent = nullptr);

    static KeyboardModel *create(QQmlEngine *, QJSEngine *);
    static KeyboardModel *global();

    QString activeLayoutsString() const { return m_activeLayoutsString; }
    QVariantList activeLayouts() const { return m_activeLayouts; }
    QVariantList catalogLayouts() const { return m_catalogLayouts; }
    QString switchOption() const { return m_switchOption; }
    int repeatRate() const { return m_repeatRate; }
    int repeatDelay() const { return m_repeatDelay; }
    bool numlockOnBoot() const { return m_numlockOnBoot; }

    void setSwitchOption(const QString &opt);
    void setRepeatRate(int rate);
    void setRepeatDelay(int delay);
    void setNumlockOnBoot(bool enabled);

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void addLayout(const QString &code);
    Q_INVOKABLE void removeLayout(int index);
    Q_INVOKABLE void moveLayout(int fromIndex, int toIndex);

signals:
    void layoutsChanged();
    void switchOptionChanged();
    void repeatParamsChanged();
    void numlockChanged();
    void operationResult(bool success, const QString &message);

private:
    void loadCatalog();
    void queryHyprlandState();
    void applyLayoutsToCompositor();
    void applyOptionToCompositor();
    void applyRepeatToCompositor();

    QString m_activeLayoutsString;
    QVariantList m_activeLayouts;
    QVariantList m_catalogLayouts;
    QString m_switchOption = QStringLiteral("grp:alt_shift_toggle");
    int m_repeatRate = 25;
    int m_repeatDelay = 600;
    bool m_numlockOnBoot = true;

    SettingsStore *m_store = nullptr;
};

} // namespace gf
