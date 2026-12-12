#pragma once

#include <QObject>
#include <QSet>
#include <QPair>
#include <QStringList>
#include <QVector>
#include <QTimer>
#include <QVariantMap>

namespace gf {

class SettingsStore;

/**
 * Translates settings.json into Hyprland configuration.
 *
 * This Hyprland is the Lua-config fork, so the output is Lua, not an ini
 * fragment: `hyprctl keyword` is refused by its parser, and a
 * `source = ...conf` line is never read.
 *
 * Ownership rule: we own exactly one file,
 * ~/.config/hypr/custom/quasar-generated.lua, inside the folder the user's
 * own hyprland.lua already loads. The hook that dofiles it lives in
 * custom/quasar.lua next to the effects and gestures hooks. The user's
 * hand-written Lua is never edited, and only settings the user actually
 * changed are rendered -- see renderConfig().
 *
 * Writes are triggered by SettingsStore::persisted (already 400 ms debounced)
 * and coalesced again for 150 ms, so dragging a gaps slider produces one file
 * write and one `hyprctl eval`, not sixty.
 */
class HyprlandBackend : public QObject
{
    Q_OBJECT

public:
    explicit HyprlandBackend(SettingsStore *store, QObject *parent = nullptr);

    static QString generatedConfPath();
    static QString hyprlandConfPath();
    /** custom/quasar.lua -- the hook the user's config already requires. */
    static QString hookPath();

    /** True when custom/quasar.lua already loads our generated file. */
    Q_INVOKABLE static bool sourceLinePresent();
    /** Adds the dofile block to custom/quasar.lua, after a backup. */
    Q_INVOKABLE static bool addSourceLine();

    /** Monitor names from `hyprctl -j monitors`, or a sane fallback off-session. */
    Q_INVOKABLE static QStringList monitors();

    /** Checks if a live Hyprland compositor session is running. */
    Q_INVOKABLE static bool isSessionActive();

    /** Sends a command directly to the Hyprland UNIX domain socket. */
    Q_INVOKABLE static bool sendSocketCommand(const QString &command);

    /** Sends a 'keyword <option> <value>' command to Hyprland socket. */
    /// Applies a config option given in hyprland.conf notation
    /// ("input:touchpad:tap-to-click"). Translated to the Lua config API,
    /// because `keyword` is refused outright by the non-legacy parser.
    Q_INVOKABLE static bool sendKeyword(const QString &option, const QString &value);

    /// Applies one window rule live, e.g. sendWindowRule("float",
    /// "class:^(kitty)$", ""). Returns false when the rule is not understood.
    Q_INVOKABLE static bool sendWindowRule(const QString &action, const QString &criteria,
                                           const QString &value);

    /** Sends multiple commands in a single batch to Hyprland socket. */
    Q_INVOKABLE static bool sendBatch(const QStringList &commands);

    /** Applies a wallpaper through swww, optionally to one output. */
    Q_INVOKABLE bool applyWallpaper(const QString &path, const QString &output = {});

    /** Renders the fragment without writing it (used by tests and the preview). */
    QString renderConfig() const;
    void applyRevertedToDefault();

    /** settings key -> hl.config path, for every option this fork understands. */
    static QVector<QPair<QString, QString>> optionMap();

public slots:
    /** Renders + writes immediately, bypassing the coalesce timer. */
    void writeNow();

signals:
    void configWritten(const QString &path);
    void writeFailed(const QString &path, const QString &reason);

private:
    bool patchTouchesUs(const QVariantMap &patch) const;
    void scheduleWrite();

    QString renderDeviceSection() const;
    /// True when the key is absent or still at the shipped default.
    bool isUntouched(const QString &key) const;
    /** Adds the dofile block if it is missing; called on every write. */
    static void ensureHookLoads();

    SettingsStore *m_store = nullptr;
    QTimer m_coalesce;
    QString m_lastWritten;   // skip identical writes; hyprctl reload is not free

    /// Ключи, попавшие в файл прошлый раз, и попавшие сейчас. Разница между
    /// ними — настройки, вернувшиеся к умолчанию. Из файла они справедливо
    /// исчезают, но живому композитору об этом надо сказать отдельно.
    QSet<QString> m_lastRendered;
    mutable QSet<QString> m_rendered;
};

} // namespace gf
