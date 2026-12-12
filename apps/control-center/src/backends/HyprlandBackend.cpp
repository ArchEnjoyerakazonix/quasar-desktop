#include "HyprlandBackend.h"

#include "Paths.h"
#include "SettingsSchema.h"
#include "SettingsStore.h"

#include <QColor>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonObject>
#include <QJsonDocument>
#include <QLocalSocket>
#include <QHash>
#include <QLoggingCategory>
#include <QProcess>
#include <QSaveFile>
#include <QTextStream>

namespace gf {

Q_LOGGING_CATEGORY(lcHypr, "quasar.hyprland")

namespace {

// On top of the store's 400 ms persist debounce. Two sliders moved together
// become one file write.
constexpr int kCoalesceMs = 150;
constexpr const char *kMarker = "quasar-generated.lua";

/** #RRGGBB -> rgba(rrggbbaa), which is what Hyprland expects. */
QString toHyprColor(const QString &hex, int alphaPercent = 100)
{
    const QColor color(hex);
    if (!color.isValid())
        return QStringLiteral("rgba(7cd9a2ff)");
    const int alpha = qBound(0, alphaPercent * 255 / 100, 255);
    return QStringLiteral("rgba(%1%2%3%4)")
        .arg(color.red(), 2, 16, QLatin1Char('0'))
        .arg(color.green(), 2, 16, QLatin1Char('0'))
        .arg(color.blue(), 2, 16, QLatin1Char('0'))
        .arg(alpha, 2, 16, QLatin1Char('0'));
}

/** Hyprland animation durations are in deciseconds. */
int ds(double milliseconds)
{
    return qMax(1, qRound(milliseconds / 100.0));
}

bool writeTextAtomically(const QString &path, const QString &text)
{
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text))
        return false;
    QTextStream out(&file);
    out << text;
    return file.commit();
}

/** Only talk to hyprctl when we are actually inside a Hyprland session. */
bool inHyprlandSession()
{
    return !qEnvironmentVariableIsEmpty("HYPRLAND_INSTANCE_SIGNATURE");
}

} // namespace

HyprlandBackend::HyprlandBackend(SettingsStore *store, QObject *parent)
    : QObject(parent)
    , m_store(store)
{
    m_coalesce.setSingleShot(true);
    m_coalesce.setInterval(kCoalesceMs);
    connect(&m_coalesce, &QTimer::timeout, this, &HyprlandBackend::writeNow);

    // React to what was actually persisted, not to every keystroke: the store
    // has already debounced and coalesced by the time this fires.
    connect(m_store, &SettingsStore::persisted, this,
            [this](const QString &, const QVariantMap &patch, quint64, const QString &) {
        if (patchTouchesUs(patch))
            scheduleWrite();
    });

    // Write once at startup so a fresh install has a valid fragment before the
    // user changes anything. Deferred so construction stays cheap.
    QTimer::singleShot(0, this, &HyprlandBackend::writeNow);
}

QString HyprlandBackend::generatedConfPath()
{
    const QString configured =
        SettingsStore::instance()->value(QStringLiteral("advanced.hyprland.generatedConfPath")).toString();
    if (!configured.isEmpty()) {
        QString path = configured;
        if (path.startsWith(QLatin1Char('~')))
            path.replace(0, 1, QDir::homePath());
        return path;
    }
    return QDir::homePath() + QStringLiteral("/.config/hypr/custom/") + QLatin1String(kMarker);
}

QString HyprlandBackend::hyprlandConfPath()
{
    return QDir::homePath() + QStringLiteral("/.config/hypr/hyprland.conf");
}

bool HyprlandBackend::patchTouchesUs(const QVariantMap &patch) const
{
    // The schema says which backend owns each key, so an unrelated change (a
    // notification timeout, say) never rewrites the Hyprland fragment.
    const SettingsSchema &schema = SettingsSchema::instance();
    for (auto it = patch.begin(); it != patch.end(); ++it) {
        if (it.key().startsWith(QLatin1String("windowManager."))
            || it.key().startsWith(QLatin1String("appearance.effects."))
            || it.key() == QLatin1String("appearance.cornerRadius"))
            return true;

        const auto entry = schema.entry(it.key());
        if (entry && entry->backend == QLatin1String("hyprland"))
            return true;
    }
    return false;
}

void HyprlandBackend::scheduleWrite()
{
    m_coalesce.start();
}

void HyprlandBackend::writeNow()
{
    if (!m_store->value(QStringLiteral("advanced.hyprland.writeGeneratedConf")).toBool()) {
        qCDebug(lcHypr) << "generated conf disabled; skipping";
        return;
    }

    const QString path = generatedConfPath();
    const QString text = renderConfig();

    // Identical content means nothing to do -- and no reload, which would
    // otherwise flicker every window border for no reason.
    if (text == m_lastWritten) {
        qCDebug(lcHypr) << "config unchanged";
        return;
    }

    paths::ensureDir(QFileInfo(path).absolutePath());
    if (!writeTextAtomically(path, text)) {
        qCWarning(lcHypr) << "failed to write" << path;
        emit writeFailed(path, tr("Could not write %1").arg(path));
        return;
    }

    m_lastWritten = text;
    qCInfo(lcHypr) << "wrote" << path;
    emit configWritten(path);

    // Make sure the file is actually loaded next time Hyprland reads its
    // config; a file nobody sources is how this backend spent its whole life
    // writing to /dev/null.
    ensureHookLoads();

    if (!inHyprlandSession())
        return;

    // Apply the same chunk right now. `hyprctl reload` would work too, but it
    // re-runs the entire Lua config and throws away anything else applied live
    // since startup -- including what the settings models just did.
    if (!text.trimmed().isEmpty())
        sendSocketCommand(QStringLiteral("eval ") + text);

    applyRevertedToDefault();
}


// ---------------------------------------------------------------------------
// Rendering
//
// This Hyprland is the Lua-config fork: it refuses `hyprctl keyword` outright
// ("keyword can't work with non-legacy parsers. Use eval.") and never reads a
// hyprland.conf fragment. So we render Lua, drop it in ~/.config/hypr/custom/
// -- the folder the user's own hyprland.lua already loads -- and apply the same
// chunk live with `hyprctl eval`.
//
// Only keys the user has actually changed are rendered. A generated file that
// spelled out every default would overwrite a hand-written Lua config the
// moment it appeared: the shipped defaults are not this machine's values
// (key repeat 25 vs 35, green borders vs the themed ones), and the user never
// asked for them.
// ---------------------------------------------------------------------------

namespace {

/// One `a.b.c = value` pair on its way into an hl.config table.
struct LuaEntry
{
    QStringList path;
    QString literal;
};

QString luaLiteral(const QVariant &value)
{
    switch (value.typeId()) {
    case QMetaType::Bool:
        return value.toBool() ? QStringLiteral("true") : QStringLiteral("false");
    case QMetaType::Int:
    case QMetaType::UInt:
    case QMetaType::LongLong:
    case QMetaType::ULongLong:
        return QString::number(value.toLongLong());
    case QMetaType::Double:
    case QMetaType::Float: {
        QString number = QString::number(value.toDouble(), 'f', 3);
        while (number.contains(QLatin1Char('.')) && number.endsWith(QLatin1Char('0')))
            number.chop(1);
        if (number.endsWith(QLatin1Char('.')))
            number.chop(1);
        return number;
    }
    default:
        break;
    }
    QString text = value.toString();
    text.replace(QLatin1Char('\\'), QLatin1String("\\\\"));
    text.replace(QLatin1Char('"'), QLatin1String("\\\""));
    return QLatin1Char('"') + text + QLatin1Char('"');
}

/// Nests the entries back into Lua tables. Sorted, so an unchanged config
/// renders byte-identical and writeNow() can skip the write.
QString renderEntries(const QVector<LuaEntry> &entries, int depth)
{
    const QString indent(depth * 4, QLatin1Char(' '));
    QStringList leafNames;
    QHash<QString, QString> leaves;
    QStringList groupNames;
    QHash<QString, QVector<LuaEntry>> groups;

    for (const LuaEntry &entry : entries) {
        if (entry.path.isEmpty())
            continue;
        const QString head = entry.path.first();
        if (entry.path.size() == 1) {
            if (!leaves.contains(head))
                leafNames << head;
            leaves.insert(head, entry.literal);
        } else {
            if (!groups.contains(head))
                groupNames << head;
            groups[head].append(LuaEntry{ entry.path.mid(1), entry.literal });
        }
    }
    leafNames.sort();
    groupNames.sort();

    QString out;
    QTextStream s(&out);
    for (const QString &name : std::as_const(leafNames))
        s << indent << name << " = " << leaves.value(name) << ",\n";
    for (const QString &name : std::as_const(groupNames)) {
        s << indent << name << " = {\n"
          << renderEntries(groups.value(name), depth + 1)
          << indent << "},\n";
    }
    return out;
}

/// #RRGGBB -> the rgba(rrggbbaa) string Hyprland wants for a border colour.
QString borderColour(const QString &hex)
{
    const QColor colour(hex);
    if (!colour.isValid())
        return QString();
    return QStringLiteral("rgba(%1%2%3ff)")
        .arg(colour.red(), 2, 16, QLatin1Char('0'))
        .arg(colour.green(), 2, 16, QLatin1Char('0'))
        .arg(colour.blue(), 2, 16, QLatin1Char('0'));
}

} // namespace

QVector<QPair<QString, QString>> HyprlandBackend::optionMap()
{
    // settings key -> the Lua path under hl.config. Every option here was
    // checked against `hyprctl getoption` on the running compositor; anything
    // it does not know is left out rather than written and silently ignored.
    return {
        { QStringLiteral("windowManager.gapsIn"),              QStringLiteral("general.gaps_in") },
        { QStringLiteral("windowManager.gapsOut"),             QStringLiteral("general.gaps_out") },
        { QStringLiteral("windowManager.borderSize"),          QStringLiteral("general.border_size") },
        { QStringLiteral("windowManager.layout"),              QStringLiteral("general.layout") },
        { QStringLiteral("windowManager.tiling.preserveSplit"),QStringLiteral("dwindle.preserve_split") },
        { QStringLiteral("windowManager.tiling.smartSplit"),   QStringLiteral("dwindle.smart_split") },
        { QStringLiteral("windowManager.tiling.followMouse"),  QStringLiteral("input.follow_mouse") },
        { QStringLiteral("windowManager.animations.enabled"),  QStringLiteral("animations.enabled") },
        { QStringLiteral("input.keyboard.repeatRate"),         QStringLiteral("input.repeat_rate") },
        { QStringLiteral("input.keyboard.repeatDelayMs"),      QStringLiteral("input.repeat_delay") },
        { QStringLiteral("input.mouse.sensitivity"),           QStringLiteral("input.sensitivity") },
        { QStringLiteral("input.mouse.accelProfile"),          QStringLiteral("input.accel_profile") },
        { QStringLiteral("input.mouse.scrollFactor"),          QStringLiteral("input.scroll_factor") },
        { QStringLiteral("input.mouse.naturalScroll"),         QStringLiteral("input.natural_scroll") },
        { QStringLiteral("input.mouse.leftHanded"),            QStringLiteral("input.left_handed") },
        // Hyphens do not survive the Lua parser: tap_and_drag lands,
        // ["tap-and-drag"] is accepted and then ignored.
        { QStringLiteral("input.touchpad.tapAndDrag"),         QStringLiteral("input.touchpad.tap_and_drag") },
        { QStringLiteral("input.touchpad.clickfinger"),        QStringLiteral("input.touchpad.clickfinger_behavior") },
        { QStringLiteral("input.touchpad.scrollFactor"),       QStringLiteral("input.touchpad.scroll_factor") },
        { QStringLiteral("input.touchpad.naturalScroll"),      QStringLiteral("input.touchpad.natural_scroll") },
        { QStringLiteral("input.touchpad.disableWhileTyping"), QStringLiteral("input.touchpad.disable_while_typing") },
        { QStringLiteral("input.touchpad.tapToClick"),         QStringLiteral("input.touchpad.tap_to_click") },
        { QStringLiteral("desktop.workspaces.cycle"),          QStringLiteral("binds.allow_workspace_cycles") },
        { QStringLiteral("accessibility.cursorTimeout"),       QStringLiteral("cursor.inactive_timeout") },
        { QStringLiteral("desktop.gestures.swipeDistance"),    QStringLiteral("gestures.workspace_swipe_distance") },
        { QStringLiteral("desktop.gestures.swipeInvert"),      QStringLiteral("gestures.workspace_swipe_invert") },
    };
}

bool HyprlandBackend::isUntouched(const QString &key) const
{
    // Absent from settings.json, or present but still holding the shipped
    // default. The second half matters: changing a setting and changing it
    // back leaves the key behind, and rendering it would pin our default over
    // whatever the user's own Lua config sets -- which is how a restore of
    // "key repeat 25" once overrode a hand-written 35.
    return m_store->isDefault(key) || m_store->value(key) == m_store->defaultValue(key);
}

QString HyprlandBackend::renderConfig() const
{
    QVector<LuaEntry> entries;
    m_rendered.clear();

    for (const auto &pair : optionMap()) {
        // Untouched keys stay out: the file exists to preserve the user's
        // choices, not to impose ours on a config we did not write.
        if (isUntouched(pair.first))
            continue;
        const QVariant value = m_store->value(pair.first);
        if (!value.isValid())
            continue;
        m_rendered.insert(pair.first);
        entries.append(LuaEntry{ pair.second.split(QLatin1Char('.')), luaLiteral(value) });
    }

    // vrr is an enum in the schema and an int in Hyprland.
    if (!isUntouched(QStringLiteral("system.display.vrr"))) {
        const QString mode = m_store->value(QStringLiteral("system.display.vrr")).toString();
        const int vrr = mode == QLatin1String("on") ? 1
                      : mode == QLatin1String("fullscreenOnly") ? 2
                      : 0;
        entries.append(LuaEntry{ { QStringLiteral("misc"), QStringLiteral("vrr") },
                                 QString::number(vrr) });
    }

    for (const auto &pair : QVector<QPair<QString, QString>>{
             { QStringLiteral("windowManager.borderColorActive"),   QStringLiteral("active_border") },
             { QStringLiteral("windowManager.borderColorInactive"), QStringLiteral("inactive_border") } }) {
        if (isUntouched(pair.first))
            continue;
        const QString colour = borderColour(m_store->value(pair.first).toString());
        if (colour.isEmpty())
            continue;
        entries.append(LuaEntry{ { QStringLiteral("general"), QStringLiteral("col"), pair.second },
                                 QLatin1Char('"') + colour + QLatin1Char('"') });
    }

    QString out;
    QTextStream s(&out);
    s << "-- " << kMarker << "\n"
      << "-- Generated by Quasar Control Center from settings.json.\n"
      << "-- Do not edit: it is rewritten whenever a setting changes. Only\n"
      << "-- settings you have actually changed appear here.\n"
      << "-- Written " << QDateTime::currentDateTime().toString(Qt::ISODate) << "\n\n";

    if (!entries.isEmpty())
        s << "hl.config({\n" << renderEntries(entries, 1) << "})\n";

    // Fixed workspaces: Hyprland creates workspaces on demand, so "a fixed set
    // of N" means N persistent rules. Without this the Workspaces page could
    // set a count and a mode that changed nothing at all.
    if (m_store->value(QStringLiteral("desktop.workspaces.mode")).toString()
        == QLatin1String("fixed")) {
        const int count = qBound(1, m_store->value(QStringLiteral("desktop.workspaces.count")).toInt(), 10);
        s << '\n';
        for (int i = 1; i <= count; ++i)
            s << "hl.workspace_rule({ workspace = \"" << i << "\", persistent = true })\n";
    }

    // Pointer speed is a device property -- there is no input:touchpad:sensitivity --
    // so it has to be addressed by device name.
    const QString deviceLines = renderDeviceSection();
    if (!deviceLines.isEmpty())
        s << '\n' << deviceLines;

    return out;
}

QString HyprlandBackend::renderDeviceSection() const
{
    if (isUntouched(QStringLiteral("input.touchpad.sensitivity")))
        return QString();

    QProcess process;
    process.start(QStringLiteral("hyprctl"), {QStringLiteral("-j"), QStringLiteral("devices")});
    if (!process.waitForFinished(1500))
        return QString();

    const QJsonObject devices =
        QJsonDocument::fromJson(process.readAllStandardOutput()).object();

    QString out;
    QTextStream s(&out);
    const QJsonArray mice = devices.value(QStringLiteral("mice")).toArray();
    for (const QJsonValue &entry : mice) {
        const QString name = entry.toObject().value(QStringLiteral("name")).toString();
        if (!name.contains(QLatin1String("touchpad"), Qt::CaseInsensitive))
            continue;
        s << "hl.device({ name = \"" << name << "\", sensitivity = "
          << luaLiteral(m_store->value(QStringLiteral("input.touchpad.sensitivity")))
          << " })\n";
    }
    return out;
}

QString HyprlandBackend::hookPath()
{
    return QDir::homePath() + QStringLiteral("/.config/hypr/custom/quasar.lua");
}

bool HyprlandBackend::sourceLinePresent()
{
    QFile file(hookPath());
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
        return false;
    return QString::fromUtf8(file.readAll()).contains(QLatin1String(kMarker));
}

bool HyprlandBackend::addSourceLine()
{
    if (sourceLinePresent())
        return true;

    const QString target = hookPath();
    if (QFileInfo::exists(target)) {
        // Back up before touching a file the user may have edited.
        const QString backup = paths::backupFileFor(target);
        if (!QFile::copy(target, backup))
            qCWarning(lcHypr) << "could not back up" << target;
    } else {
        paths::ensureDir(QFileInfo(target).absolutePath());
    }

    QFile file(target);
    if (!file.open(QIODevice::Append | QIODevice::Text)) {
        qCWarning(lcHypr) << "could not open" << target;
        return false;
    }

    // The same guarded dofile the effects and gestures hooks use: a missing or
    // broken generated file must never take the whole config down with it.
    QTextStream out(&file);
    out << "\n-- Added by Quasar Control Center: loads the settings it owns.\n"
        << "-- Delete this block to opt out.\n"
        << "local generated_path = os.getenv(\"HOME\") .. \"/.config/hypr/custom/"
        << kMarker << "\"\n"
        << "local generated = io.open(generated_path, \"r\")\n"
        << "if generated then\n"
        << "    generated:close()\n"
        << "    local ok, err = pcall(dofile, generated_path)\n"
        << "    if not ok then\n"
        << "        print(\"[quasar] Failed to load generated config: \" .. tostring(err))\n"
        << "    end\n"
        << "end\n";

    qCInfo(lcHypr) << "hooked" << kMarker << "into" << target;
    return true;
}

void HyprlandBackend::ensureHookLoads()
{
    if (!sourceLinePresent())
        addSourceLine();
}

QStringList HyprlandBackend::monitors()
{
    if (!inHyprlandSession())
        return {QStringLiteral("eDP-1")};

    QProcess process;
    process.start(QStringLiteral("hyprctl"), {QStringLiteral("-j"), QStringLiteral("monitors")});
    if (!process.waitForFinished(1500))
        return {QStringLiteral("eDP-1")};

    const QJsonArray array = QJsonDocument::fromJson(process.readAllStandardOutput()).array();
    QStringList names;
    for (const QJsonValue &value : array)
        names << value.toObject().value(QStringLiteral("name")).toString();

    return names.isEmpty() ? QStringList{QStringLiteral("eDP-1")} : names;
}

/// Досылает композитору настройки, вернувшиеся к умолчанию.
///
/// Из файла такой ключ исчезает, и это правильно: файл не должен навязывать
/// наши умолчания конфигу, который писали не мы. Но живой Hyprland остаётся с
/// прежним значением, и настройка выглядит односторонней: раскладку меняешь на
/// master — встаёт, возвращаешь на dwindle — не происходит ничего до
/// перезапуска. Так вело себя всё, что есть в optionMap().
///
/// Для живого сеанса той дилеммы нет: человек только что выбрал это значение
/// руками, и показать его — ровно то, о чём он попросил.
void HyprlandBackend::applyRevertedToDefault()
{
    const QSet<QString> reverted = m_lastRendered - m_rendered;
    m_lastRendered = m_rendered;
    if (reverted.isEmpty() || !inHyprlandSession())
        return;

    QVector<LuaEntry> entries;
    for (const auto &pair : optionMap()) {
        if (!reverted.contains(pair.first))
            continue;
        const QVariant value = m_store->defaultValue(pair.first);
        if (!value.isValid())
            continue;
        entries.append(LuaEntry{ pair.second.split(QLatin1Char('.')), luaLiteral(value) });
    }
    if (entries.isEmpty())
        return;

    sendSocketCommand(QStringLiteral("eval hl.config({\n") + renderEntries(entries, 1)
                      + QStringLiteral("})"));
}

bool HyprlandBackend::applyWallpaper(const QString &path, const QString &output)
{
    auto value = [this](const char *key) { return m_store->value(QLatin1String(key)); };

    QStringList arguments{QStringLiteral("img")};
    if (!output.isEmpty())
        arguments << QStringLiteral("--outputs") << output;

    const QString transition = value("desktop.wallpaper.transition").toString();
    const int transitionMs = value("desktop.wallpaper.transitionMs").toInt();
    arguments << QStringLiteral("--transition-type")
              << (transition == QLatin1String("none") ? QStringLiteral("simple") : transition)
              << QStringLiteral("--transition-duration")
              << QString::number(qMax(0.0, transitionMs / 1000.0), 'f', 2)
              << path;

    const bool started = QProcess::startDetached(QStringLiteral("swww"), arguments);
    if (!started)
        qCWarning(lcHypr) << "swww not available; wallpaper recorded but not applied live";
    return started;
}

bool HyprlandBackend::isSessionActive()
{
    return inHyprlandSession();
}

bool HyprlandBackend::sendSocketCommand(const QString &command)
{
    if (!inHyprlandSession() || command.trimmed().isEmpty())
        return false;

    const QString his = qEnvironmentVariable("HYPRLAND_INSTANCE_SIGNATURE");
    if (his.isEmpty())
        return false;

    QString socketPath;
    const QString xdgRuntime = qEnvironmentVariable("XDG_RUNTIME_DIR");
    if (!xdgRuntime.isEmpty()) {
        socketPath = xdgRuntime + QStringLiteral("/hypr/") + his + QStringLiteral("/.socket.sock");
    }
    if (socketPath.isEmpty() || !QFile::exists(socketPath)) {
        socketPath = QStringLiteral("/tmp/hypr/") + his + QStringLiteral("/.socket.sock");
    }

    if (QFile::exists(socketPath)) {
        QLocalSocket socket;
        socket.connectToServer(socketPath);
        if (socket.waitForConnected(150)) {
            socket.write(command.toUtf8());
            socket.flush();
            socket.waitForReadyRead(200);
            socket.close();
            return true;
        }
    }

    // Fallback to hyprctl command
    const QStringList args = command.split(QLatin1Char(' '), Qt::SkipEmptyParts);
    if (!args.isEmpty()) {
        return QProcess::startDetached(QStringLiteral("hyprctl"), args);
    }
    return false;
}

namespace {

/// Formats a value the way the Lua config expects.
QString luaValue(const QString &raw)
{
    if (raw.compare(QLatin1String("true"), Qt::CaseInsensitive) == 0)
        return QStringLiteral("true");
    if (raw.compare(QLatin1String("false"), Qt::CaseInsensitive) == 0)
        return QStringLiteral("false");

    bool isNumber = false;
    raw.toDouble(&isNumber);
    if (isNumber && !raw.isEmpty())
        return raw;

    QString quoted = raw;
    quoted.replace(QLatin1Char('\\'), QLatin1String("\\\\"));
    quoted.replace(QLatin1Char('\''), QLatin1String("\\'"));
    return QLatin1Char('\'') + quoted + QLatin1Char('\'');
}

/// hyprland.conf spellings that the Lua config knows under another name.
QString luaKey(const QString &segment)
{
    static const QHash<QString, QString> kAliases = {
        { QStringLiteral("dwt"), QStringLiteral("disable_while_typing") },
        { QStringLiteral("noblur"), QStringLiteral("no_blur") },
    };
    const QString normalised = QString(segment).replace(QLatin1Char('-'), QLatin1Char('_'));
    return kAliases.value(segment, kAliases.value(normalised, normalised));
}

} // namespace

bool HyprlandBackend::sendKeyword(const QString &option, const QString &value)
{
    const QStringList path = option.split(QLatin1Char(':'), Qt::SkipEmptyParts);
    if (path.size() < 2) {
        qCWarning(lcHypr) << "not a config option path:" << option;
        return false;
    }

    QString lua = luaKey(path.last()) + QStringLiteral(" = ") + luaValue(value);
    for (int i = path.size() - 2; i >= 0; --i)
        lua = luaKey(path.at(i)) + QStringLiteral(" = { ") + lua + QStringLiteral(" }");

    return sendSocketCommand(QStringLiteral("eval hl.config({ %1 })").arg(lua));
}

bool HyprlandBackend::sendWindowRule(const QString &action, const QString &criteria,
                                     const QString &value)
{
    // "class:^(kitty)$" -> match = { class = '^(kitty)$' }
    const int sep = criteria.indexOf(QLatin1Char(':'));
    if (sep <= 0) {
        qCWarning(lcHypr) << "window rule criteria must be <field>:<regex>:" << criteria;
        return false;
    }
    const QString field = luaKey(criteria.left(sep));
    const QString pattern = criteria.mid(sep + 1);

    const QString property = value.isEmpty()
                                 ? luaKey(action) + QStringLiteral(" = true")
                                 : luaKey(action) + QStringLiteral(" = ") + luaValue(value.section(QLatin1Char(' '), 0, 0));

    return sendSocketCommand(QStringLiteral("eval hl.window_rule({ match = { %1 = %2 }, %3 })")
                                 .arg(field, luaValue(pattern), property));
}

bool HyprlandBackend::sendBatch(const QStringList &commands)
{
    if (commands.isEmpty())
        return false;
    return sendSocketCommand(QStringLiteral("[[BATCH]] ") + commands.join(QStringLiteral(" ; ")));
}

} // namespace gf
