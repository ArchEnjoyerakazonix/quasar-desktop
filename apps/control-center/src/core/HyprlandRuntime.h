#pragma once

#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariant>

#include <functional>

namespace gf {

/// Live configuration channel for Hyprland.
///
/// `hyprctl keyword` only works with the legacy config parser -- on a Lua
/// configuration it answers "keyword can't work with non-legacy parsers" and
/// still exits 0, so every caller silently believed it had applied a setting.
/// Everything here goes through `hyprctl eval` and the Lua config API instead,
/// and reports failure by inspecting the reply rather than the exit code.
class HyprlandRuntime
{
public:
    using RevertFn = std::function<void()>;

    /// True when a compositor instance is reachable at all.
    static bool available();

    /// `hl.config({ <section> = { <key> = <value> } })`
    static void applyOption(QObject *context, const QString &section, const QString &key,
                            const QVariant &value, RevertFn revert = {});

    /// `hl.device({ name = <device>, <key> = <value> })`
    static void applyDeviceOption(QObject *context, const QString &device, const QString &key,
                                  const QVariant &value, RevertFn revert = {});

    /// Runs arbitrary Lua in the compositor, with the same reply checking.
    static void applyLua(QObject *context, const QString &code, RevertFn revert = {});

    /// Runs a plain hyprctl subcommand (setcursor, reload, ...). Like eval,
    /// these answer "ok" on success and still exit 0 on refusal.
    static void run(QObject *context, const QStringList &args, RevertFn revert = {});

    /// Formats \a value the way the Lua config expects (numbers bare, booleans
    /// bare, everything else quoted and escaped).
    static QString luaLiteral(const QVariant &value);
};

} // namespace gf
