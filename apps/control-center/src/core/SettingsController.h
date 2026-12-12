#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QTimer>
#include <QUndoStack>
#include <QVariantMap>

namespace gf {
class SettingsStore;
}

/// QML singleton `Settings` -- the only settings surface QML is allowed to touch.
///
/// Responsibilities:
///  * key-path get/set with instant apply (the store debounces the write);
///  * a QUndoStack so every change is reversible;
///  * the Undo snackbar state (label + 6 s visibility window);
///  * grouped edits via beginTransaction()/commitTransaction(), so "Apply theme"
///    is one undo step instead of forty.
class SettingsController : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Settings)
    QML_SINGLETON

    Q_PROPERTY(quint64 revision READ revision NOTIFY revisionChanged)
    Q_PROPERTY(bool canUndo READ canUndo NOTIFY undoStateChanged)
    Q_PROPERTY(bool canRedo READ canRedo NOTIFY undoStateChanged)
    Q_PROPERTY(QString undoText READ undoText NOTIFY undoStateChanged)

    // ---- snackbar -----------------------------------------------------
    Q_PROPERTY(bool snackbarVisible READ snackbarVisible NOTIFY snackbarChanged)
    Q_PROPERTY(QString snackbarText READ snackbarText NOTIFY snackbarChanged)
    Q_PROPERTY(bool snackbarIsError READ snackbarIsError NOTIFY snackbarChanged)

public:
    static SettingsController *create(QQmlEngine *, QJSEngine *);
    static SettingsController *global();

    quint64 revision() const;
    bool canUndo() const { return m_undoStack.canUndo(); }
    bool canRedo() const { return m_undoStack.canRedo(); }
    QString undoText() const { return m_undoStack.undoText(); }

    bool snackbarVisible() const { return m_snackbarVisible; }
    QString snackbarText() const { return m_snackbarText; }
    bool snackbarIsError() const { return m_snackbarIsError; }

    // ---- QML API ------------------------------------------------------

    /// Effective value for a key path, e.g. "windowManager.switcher.style".
    Q_INVOKABLE QVariant value(const QString &path) const;

    /// Instant apply + undoable. \a label is what the snackbar says; when empty
    /// a readable one is derived from the schema title or the key itself.
    /// \a silent writes without raising the Undo snackbar. The change is
    /// still on the undo stack and Ctrl+Z still takes it back -- it is only the
    /// toast that is suppressed, for controls the user drives repeatedly and
    /// watches the result of directly.
    Q_INVOKABLE bool setValue(const QString &path, const QVariant &value,
                              const QString &label = QString(), bool silent = false);

    /// Applies many keys as a single undo step.
    Q_INVOKABLE bool setMany(const QVariantMap &patch, const QString &label = QString(),
                             bool silent = false);

    /// Writes state the application keeps for the user rather than a setting
    /// the user changed: which page they were on, how big the window was.
    ///
    /// Neither belongs in the undo history -- "undo which page I was looking
    /// at" is not a thing anyone wants, and it would stand between Ctrl+Z and
    /// the change they actually meant to take back -- and neither is worth a
    /// message across the bottom of the window.
    Q_INVOKABLE void remember(const QVariantMap &patch);

    Q_INVOKABLE bool isDefault(const QString &path) const;
    Q_INVOKABLE QVariant defaultValue(const QString &path) const;
    Q_INVOKABLE bool reset(const QString &path);

    /// Group every setValue() until commitTransaction() into one undo entry.
    Q_INVOKABLE void beginTransaction(const QString &label);
    Q_INVOKABLE void commitTransaction();

    Q_INVOKABLE void undo();
    Q_INVOKABLE void redo();

    Q_INVOKABLE void showMessage(const QString &text, bool isError = false);
    Q_INVOKABLE void dismissSnackbar();

signals:
    void revisionChanged();
    void undoStateChanged();
    void snackbarChanged();

    /// Emitted for every accepted change; SettingsValue and ad-hoc QML
    /// Connections use this to stay in sync with hand edits and D-Bus writes.
    void valueChanged(const QString &path, const QVariant &value);

private:
    explicit SettingsController(gf::SettingsStore *store, QObject *parent = nullptr);

    QString labelFor(const QString &path, const QVariant &value) const;
    void offerUndo(const QString &label);

    /// Turns writes made straight through SettingsStore (every domain model does
    /// this) into a regular undo entry, so Ctrl+Z and the snackbar work on every
    /// page instead of only the two that call setValue() from QML.
    void adoptExternalChange(const QString &path, const QVariant &oldValue, const QVariant &newValue);
    void flushAdopted();

    gf::SettingsStore *m_store = nullptr;
    QUndoStack m_undoStack;
    QTimer m_snackbarTimer;

    bool m_snackbarVisible = false;
    bool m_snackbarIsError = false;
    QString m_snackbarText;

    QString m_transactionLabel;
    bool m_inTransaction = false;

    // Coalesces a burst of model writes (a slider drag, a theme apply) into one
    // undo entry. `m_applying` marks writes this controller itself performs, so
    // they are not adopted a second time.
    bool m_applying = false;
    QTimer m_adoptTimer;
    QVariantMap m_adoptAfter;
    QVariantMap m_adoptBefore;
    QVariantMap m_adoptWasDefault;

    friend class SetValueCommand;
};
