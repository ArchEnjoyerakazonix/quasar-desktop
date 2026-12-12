#pragma once

#include <QDateTime>
#include <QFileSystemWatcher>
#include <QJsonObject>
#include <QObject>
#include <QTimer>
#include <QVariantMap>

namespace gf {

/// The single source of truth for `~/.config/quasar/settings.json`.
///
/// Layering:   vendor defaults  <-  /etc overrides  <-  user file
/// We only ever *write* the user layer; the effective tree is the deep merge.
///
/// Write timing (approved):
///   setValue() applies to memory immediately and emits changed() so the UI and
///   the backends react instantly. Persisting is debounced by 400 ms and then
///   written atomically, after which persisted() carries the coalesced patch to
///   the D-Bus notifier. One slider drag = one file write, one signal.
class SettingsStore : public QObject
{
    Q_OBJECT

public:
    enum class Origin {
        Ui,        ///< a control in this app
        DBus,      ///< a remote Set/SetMany call
        File,      ///< the user edited settings.json by hand
        Internal,  ///< migration, reset, profile import
    };
    Q_ENUM(Origin)

    static SettingsStore *instance();

    /// Loads every layer, migrates the user layer if needed and starts watching
    /// the file. Safe to call once from main() before the QML engine exists.
    void load();

    QVariant value(const QString &path) const;
    QVariant defaultValue(const QString &path) const;
    bool isDefault(const QString &path) const;

    /// Validates through SettingsSchema, applies to memory, schedules a write.
    /// Returns false (and sets \a error) when the key is unknown or invalid.
    bool setValue(const QString &path, const QVariant &value, Origin origin = Origin::Ui,
                  QString *error = nullptr);

    /// Atomic multi-key apply: either every key validates, or nothing changes.
    bool setMany(const QVariantMap &patch, Origin origin = Origin::Ui, QString *error = nullptr);

    /// Drops the user override so the effective value falls back to the
    /// system/vendor layer. \a path may be a section such as "appearance.effects".
    bool reset(const QString &path, Origin origin = Origin::Ui);

    QJsonObject effective() const { return m_effective; }
    QJsonObject userLayer() const { return m_user; }
    quint64 revision() const { return m_revision; }
    bool dirty() const { return m_flushTimer.isActive(); }

    /// Forces the debounced write to happen now (used on quit).
    void flush();

signals:
    /// Emitted synchronously on every accepted change, before persistence.
    void changed(const QString &path, const QVariant &oldValue, const QVariant &newValue, gf::SettingsStore::Origin origin);

    /// Emitted after a successful atomic write, with the coalesced patch.
    void persisted(const QString &section, const QVariantMap &patch, quint64 revision, const QString &origin);

    /// The file changed underneath us (hand edit, another machine, git checkout).
    void reloadedFromDisk(const QVariantMap &patch, quint64 revision);

    void writeFailed(const QString &error);

private:
    explicit SettingsStore(QObject *parent = nullptr);

    void rebuildEffective();
    void scheduleFlush(Origin origin);
    void onFileChanged(const QString &path);
    static QString originName(Origin origin);

    QJsonObject m_vendor;      // /usr/share or :/ builtin
    QJsonObject m_system;      // /etc/quasar/settings.json
    QJsonObject m_user;        // ~/.config/quasar/settings.json  <- we write this
    QJsonObject m_effective;   // deep merge of the three

    QVariantMap m_pendingPatch;      // coalesced since the last write
    bool m_structuralRewrite = false; // a migration rewrote the tree: persist it even with no patch
    Origin m_pendingOrigin = Origin::Ui;
    quint64 m_revision = 0;
    bool m_loaded = false;
    bool m_readOnly = false;         // set when the config comes from the future
    QDateTime m_lastSelfWrite;

    QTimer m_flushTimer;             // 400 ms debounce (approved)
    QFileSystemWatcher m_watcher;
};

} // namespace gf
