#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>

namespace gf {

/**
 * ImeModel — Domain Model for Input Method Editors (Fcitx5 / IBus).
 * Complies with I12: capabilities derived strictly from active D-Bus presence.
 */
class ImeModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(bool isRunning READ isRunning NOTIFY stateChanged)
    Q_PROPERTY(QString daemonName READ daemonName NOTIFY stateChanged)
    Q_PROPERTY(QString currentInputMethod READ currentInputMethod NOTIFY stateChanged)
    Q_PROPERTY(QVariantList availableInputMethods READ availableInputMethods NOTIFY stateChanged)
    Q_PROPERTY(QString currentGroup READ currentGroup NOTIFY stateChanged)
    Q_PROPERTY(bool daemonInstalled READ daemonInstalled NOTIFY stateChanged)

public:
    explicit ImeModel(QObject *parent = nullptr);

    static ImeModel *create(QQmlEngine *, QJSEngine *);
    static ImeModel *global();

    bool isRunning() const { return m_isRunning; }
    QString daemonName() const { return m_daemonName; }
    QString currentInputMethod() const { return m_currentInputMethod; }
    QVariantList availableInputMethods() const { return m_availableInputMethods; }
    QString currentGroup() const { return m_currentGroup; }
    bool daemonInstalled() const { return m_daemonInstalled; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void restartDaemon();
    Q_INVOKABLE void toggleDaemon(bool enable);

    /// Switches the active input method to \a uniqueName (an id from
    /// availableInputMethods), the way the fcitx5 tray does.
    Q_INVOKABLE void setCurrentInputMethod(const QString &uniqueName);

signals:
    void stateChanged();
    void operationResult(bool success, const QString &message);

private:
    void queryFcitx5();

    bool m_isRunning = false;
    bool m_daemonInstalled = false;
    QString m_daemonName = QStringLiteral("fcitx5");
    QString m_currentInputMethod;
    QString m_currentGroup;
    QVariantList m_availableInputMethods;
};

} // namespace gf
