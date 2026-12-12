#pragma once

#include <QObject>
#include <QString>
#include <QVariantMap>
#include <QtQml/qqml.h>

namespace gf {

class SettingsStore;

class RawConfigModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QString rawUserJson READ rawUserJson WRITE setRawUserJson NOTIFY rawUserJsonChanged)
    Q_PROPERTY(QString effectiveJson READ effectiveJson NOTIFY effectiveJsonChanged)
    Q_PROPERTY(QString vendorJson READ vendorJson CONSTANT)
    Q_PROPERTY(bool isValidJson READ isValidJson NOTIFY validationChanged)
    Q_PROPERTY(QString validationError READ validationError NOTIFY validationChanged)
    Q_PROPERTY(bool isDirty READ isDirty NOTIFY dirtyChanged)

public:
    explicit RawConfigModel(QObject *parent = nullptr);

    static RawConfigModel *create(QQmlEngine *, QJSEngine *);
    static RawConfigModel *global();

    QString rawUserJson() const { return m_rawUserJson; }
    void setRawUserJson(const QString &text);

    QString effectiveJson() const { return m_effectiveJson; }
    QString vendorJson() const { return m_vendorJson; }
    bool isValidJson() const { return m_isValidJson; }
    QString validationError() const { return m_validationError; }
    bool isDirty() const { return m_isDirty; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE bool commitChanges();
    Q_INVOKABLE void revertChanges();

signals:
    void rawUserJsonChanged();
    void effectiveJsonChanged();
    void validationChanged();
    void dirtyChanged();
    void commitFinished(bool success, const QString &message);

private:
    void reload();
    void validateInput();

    QString m_rawUserJson;
    QString m_committedUserJson;
    QString m_effectiveJson;
    QString m_vendorJson;
    bool m_isValidJson = true;
    QString m_validationError;
    bool m_isDirty = false;

    SettingsStore *m_store = nullptr;
};

} // namespace gf
