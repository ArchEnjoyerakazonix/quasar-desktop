#include "ShortcutsModel.h"
#include <QTimer>
#include <QTextStream>
#include <QFileInfo>
#include <QFile>
#include <QDir>
#include "SettingsStore.h"
#include "HyprlandRuntime.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLoggingCategory>
#include <QProcess>

Q_LOGGING_CATEGORY(lcShortcuts, "quasar.shortcuts")

namespace gf {

static ShortcutsModel *s_scInstance = nullptr;

ShortcutsModel::ShortcutsModel(QObject *parent)
    : QAbstractListModel(parent)
{
    s_scInstance = this;
    m_categories = {
        QStringLiteral("All"),
        QStringLiteral("Navigation & Window"),
        QStringLiteral("Workspaces"),
        QStringLiteral("Apps & Launchers"),
        QStringLiteral("Media & Hardware"),
        QStringLiteral("System & Session")
    };
    fetchBinds();
}

ShortcutsModel *ShortcutsModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

ShortcutsModel *ShortcutsModel::global()
{
    if (!s_scInstance)
        s_scInstance = new ShortcutsModel();
    return s_scInstance;
}

int ShortcutsModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid()) return 0;
    return m_filteredBinds.size();
}

QVariant ShortcutsModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_filteredBinds.size())
        return QVariant();

    const auto &b = m_filteredBinds.at(index.row());
    switch (role) {
    case ModMaskRole: return b.modmask;
    case ModStrRole: return b.modStr;
    case KeyRole: return b.key;
    case DispatcherRole: return b.dispatcher;
    case ArgRole: return b.arg;
    case CategoryRole: return b.category;
    case ConflictStateRole: return b.conflictState;
    case ConflictDetailRole: return b.conflictDetail;
    case IsUserCustomRole: return b.isUserCustom;
    }
    return QVariant();
}

QHash<int, QByteArray> ShortcutsModel::roleNames() const
{
    return {
        {ModMaskRole, "modmask"},
        {ModStrRole, "modStr"},
        {KeyRole, "key"},
        {DispatcherRole, "dispatcher"},
        {ArgRole, "arg"},
        {CategoryRole, "category"},
        {ConflictStateRole, "conflictState"},
        {ConflictDetailRole, "conflictDetail"},
        {IsUserCustomRole, "isUserCustom"}
    };
}

void ShortcutsModel::setFilterCategory(const QString &cat)
{
    if (m_filterCategory != cat) {
        m_filterCategory = cat;
        emit filterChanged();
        updateFilteredList();
    }
}

void ShortcutsModel::setSearchQuery(const QString &query)
{
    if (m_searchQuery != query) {
        m_searchQuery = query;
        emit filterChanged();
        updateFilteredList();
    }
}

void ShortcutsModel::refresh()
{
    fetchBinds();
}

QString ShortcutsModel::decodeModMask(int mask) const
{
    QStringList mods;
    if (mask & 64)  mods << QStringLiteral("Super");
    if (mask & 4)   mods << QStringLiteral("Ctrl");
    if (mask & 8)   mods << QStringLiteral("Alt");
    if (mask & 1)   mods << QStringLiteral("Shift");
    return mods.join(QStringLiteral(" + "));
}

QString ShortcutsModel::categorizeBind(const QString &dispatcher, const QString &arg) const
{
    if (dispatcher.contains(QLatin1String("workspace")) || arg.contains(QLatin1String("workspace")))
        return QStringLiteral("Workspaces");
    if (dispatcher == QLatin1String("killactive") || dispatcher == QLatin1String("fullscreen") ||
        dispatcher.contains(QLatin1String("movewindow")) || dispatcher.contains(QLatin1String("togglefloating")) ||
        dispatcher.contains(QLatin1String("movefocus")))
        return QStringLiteral("Navigation & Window");
    if (dispatcher == QLatin1String("exec")) {
        if (arg.contains(QLatin1String("volume")) || arg.contains(QLatin1String("brightness")) ||
            arg.contains(QLatin1String("playerctl")) || arg.contains(QLatin1String("audio")))
            return QStringLiteral("Media & Hardware");
        if (arg.contains(QLatin1String("hyprlock")) || arg.contains(QLatin1String("exit")) ||
            arg.contains(QLatin1String("power")) || arg.contains(QLatin1String("reboot")))
            return QStringLiteral("System & Session");
        return QStringLiteral("Apps & Launchers");
    }
    return QStringLiteral("Navigation & Window");
}

void ShortcutsModel::fetchBinds()
{
    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc](int exitCode, QProcess::ExitStatus) {
        if (exitCode == 0) {
            const QByteArray data = proc->readAllStandardOutput();
            const QJsonDocument doc = QJsonDocument::fromJson(data);
            if (doc.isArray()) {
                m_allBinds.clear();
                const QJsonArray arr = doc.array();
                for (const QJsonValue &val : arr) {
                    if (!val.isObject()) continue;
                    const QJsonObject o = val.toObject();
                    ShortcutItem item;
                    item.modmask = o.value(QStringLiteral("modmask")).toInt();
                    item.modStr = decodeModMask(item.modmask);
                    item.key = o.value(QStringLiteral("key")).toString();
                    item.dispatcher = o.value(QStringLiteral("dispatcher")).toString();
                    item.arg = o.value(QStringLiteral("arg")).toString();
                    item.category = categorizeBind(item.dispatcher, item.arg);
                    item.conflictState = QStringLiteral("none");
                    m_allBinds.append(item);
                }
                analyzeConflicts();
                updateFilteredList();
                emit bindsChanged();
            }
        }
        proc->deleteLater();
    });
    proc->start(QStringLiteral("hyprctl"), {QStringLiteral("binds"), QStringLiteral("-j")});
}

void ShortcutsModel::analyzeConflicts()
{
    m_conflictCount = 0;
    for (int i = 0; i < m_allBinds.size(); ++i) {
        for (int j = i + 1; j < m_allBinds.size(); ++j) {
            if (m_allBinds[i].modmask == m_allBinds[j].modmask &&
                m_allBinds[i].key.compare(m_allBinds[j].key, Qt::CaseInsensitive) == 0 &&
                !m_allBinds[i].key.isEmpty()) {
                
                if (m_allBinds[i].dispatcher == m_allBinds[j].dispatcher &&
                    m_allBinds[i].arg == m_allBinds[j].arg) {
                    m_allBinds[i].conflictState = QStringLiteral("override");
                    m_allBinds[i].conflictDetail = QStringLiteral("Identical override binding");
                    m_allBinds[j].conflictState = QStringLiteral("override");
                    m_allBinds[j].conflictDetail = QStringLiteral("Identical override binding");
                } else {
                    m_allBinds[i].conflictState = QStringLiteral("conflict");
                    m_allBinds[i].conflictDetail = QStringLiteral("Collides with: %1 %2").arg(m_allBinds[j].dispatcher, m_allBinds[j].arg);
                    m_allBinds[j].conflictState = QStringLiteral("conflict");
                    m_allBinds[j].conflictDetail = QStringLiteral("Collides with: %1 %2").arg(m_allBinds[i].dispatcher, m_allBinds[i].arg);
                    m_conflictCount++;
                }
            }
        }
    }
}

void ShortcutsModel::updateFilteredList()
{
    beginResetModel();
    m_filteredBinds.clear();

    for (const auto &b : m_allBinds) {
        if (m_filterCategory != QLatin1String("All") && b.category != m_filterCategory)
            continue;

        if (!m_searchQuery.trimmed().isEmpty()) {
            const QString q = m_searchQuery.toLower();
            const bool matches = b.modStr.toLower().contains(q) ||
                                 b.key.toLower().contains(q) ||
                                 b.dispatcher.toLower().contains(q) ||
                                 b.arg.toLower().contains(q);
            if (!matches) continue;
        }

        m_filteredBinds.append(b);
    }
    endResetModel();
}

namespace {

/// "SUPER + T" is the shape Hyprland's Lua config expects.
QString comboOf(const QString &modStr, const QString &key)
{
    const QString mods = modStr.trimmed();
    return mods.isEmpty() ? key.trimmed() : mods + QStringLiteral(" + ") + key.trimmed();
}

QString overridesPath()
{
    return QDir::homePath() + QStringLiteral("/.config/hypr/custom/quasar-keybinds.lua");
}

/// Escapes a string for embedding in Lua source.
QString luaString(const QString &text)
{
    QString out = text;
    out.replace(QLatin1Char('\\'), QLatin1String("\\\\"));
    out.replace(QLatin1Char('"'), QLatin1String("\\\""));
    return QLatin1Char('"') + out + QLatin1Char('"');
}

/// Maps a Hyprland dispatcher onto the Lua helper that produces it.
QString luaDispatcher(const QString &dispatcher, const QString &arg)
{
    if (dispatcher == QLatin1String("exec"))
        return QStringLiteral("hl.dsp.exec_cmd(%1)").arg(luaString(arg));
    if (dispatcher == QLatin1String("workspace"))
        return QStringLiteral("hl.dsp.workspace(%1)").arg(luaString(arg));
    if (dispatcher == QLatin1String("global"))
        return QStringLiteral("hl.dsp.global(%1)").arg(luaString(arg));
    if (dispatcher == QLatin1String("layoutmsg"))
        return QStringLiteral("hl.dsp.layout(%1)").arg(luaString(arg));
    // Window actions (killactive, togglefloating, fullscreen, ...) share one helper.
    return arg.isEmpty()
               ? QStringLiteral("hl.dsp.window(%1)").arg(luaString(dispatcher))
               : QStringLiteral("hl.dsp.window(%1, %2)").arg(luaString(dispatcher), luaString(arg));
}

} // namespace

/// The user's hyprland.lua sources custom/quasar.lua; that hook is where
/// generated fragments get loaded from. We append our loader once and never
/// rewrite what is already in the file (I1/I9).
void ShortcutsModel::ensureHookSourcesOverrides()
{
    const QString hookPath = QDir::homePath() + QStringLiteral("/.config/hypr/custom/quasar.lua");
    const QString marker = QStringLiteral("quasar-keybinds.lua");

    QString existing;
    QFile hook(hookPath);
    if (hook.exists() && hook.open(QIODevice::ReadOnly | QIODevice::Text)) {
        existing = QString::fromUtf8(hook.readAll());
        hook.close();
    }
    if (existing.contains(marker))
        return;

    QDir().mkpath(QFileInfo(hookPath).absolutePath());
    if (!hook.open(QIODevice::WriteOnly | QIODevice::Append | QIODevice::Text))
        return;

    QTextStream stream(&hook);
    if (!existing.isEmpty() && !existing.endsWith(QLatin1Char('\n')))
        stream << "\n";
    stream << "\n-- Added by Quasar Control Center: user keybind overrides.\n"
           << "local keybinds_path = os.getenv(\"HOME\") .. \"/.config/hypr/custom/quasar-keybinds.lua\"\n"
           << "local fk = io.open(keybinds_path, \"r\")\n"
           << "if fk then\n"
           << "    fk:close()\n"
           << "    local ok, err = pcall(dofile, keybinds_path)\n"
           << "    if not ok then\n"
           << "        print(\"[quasar] Failed to load keybinds: \" .. tostring(err))\n"
           << "    end\n"
           << "end\n";
    hook.close();
}

QVariantMap ShortcutsModel::storedOverrides() const
{
    SettingsStore *store = SettingsStore::instance();
    return store ? store->value(QStringLiteral("input.shortcuts.overrides")).toMap() : QVariantMap();
}

QString ShortcutsModel::conflictFor(const QString &modStr, const QString &key) const
{
    for (const ShortcutItem &item : m_allBinds) {
        if (item.key.compare(key, Qt::CaseInsensitive) == 0
            && item.modStr.compare(modStr, Qt::CaseInsensitive) == 0) {
            return item.arg.isEmpty() ? item.dispatcher
                                      : item.dispatcher + QLatin1Char(' ') + item.arg;
        }
    }
    return {};
}

bool ShortcutsModel::setBinding(const QString &modStr, const QString &key,
                                const QString &dispatcher, const QString &arg)
{
    if (key.trimmed().isEmpty() || dispatcher.trimmed().isEmpty()) {
        emit bindingResult(false, tr("Pick a key and an action first"));
        return false;
    }

    SettingsStore *store = SettingsStore::instance();
    if (!store) {
        emit bindingResult(false, tr("Settings are not available"));
        return false;
    }

    QVariantMap overrides = storedOverrides();
    overrides.insert(comboOf(modStr, key),
                     QVariantMap{ { QStringLiteral("dispatcher"), dispatcher.trimmed() },
                                  { QStringLiteral("arg"), arg.trimmed() } });

    QString error;
    if (!store->setValue(QStringLiteral("input.shortcuts.overrides"), overrides,
                         SettingsStore::Origin::Ui, &error)) {
        emit bindingResult(false, error);
        return false;
    }

    persistOverridesToLua();

    // Apply live as well, so the shortcut works before the next reload.
    HyprlandRuntime::applyLua(this,
        QStringLiteral("hl.bind(%1, %2)")
            .arg(luaString(comboOf(modStr, key)), luaDispatcher(dispatcher.trimmed(), arg.trimmed())));

    emit bindingResult(true, tr("%1 now runs %2").arg(comboOf(modStr, key), dispatcher.trimmed()));
    QTimer::singleShot(400, this, &ShortcutsModel::refresh);
    return true;
}

bool ShortcutsModel::removeBinding(const QString &modStr, const QString &key)
{
    SettingsStore *store = SettingsStore::instance();
    if (!store)
        return false;

    QVariantMap overrides = storedOverrides();
    const QString combo = comboOf(modStr, key);
    if (!overrides.contains(combo)) {
        emit bindingResult(false, tr("That shortcut comes from your own config, so it is not removed here"));
        return false;
    }

    overrides.remove(combo);
    store->setValue(QStringLiteral("input.shortcuts.overrides"), overrides);
    persistOverridesToLua();

    HyprlandRuntime::applyLua(this, QStringLiteral("hl.unbind(%1)").arg(luaString(combo)));

    emit bindingResult(true, tr("Removed the override for %1").arg(combo));
    QTimer::singleShot(400, this, &ShortcutsModel::refresh);
    return true;
}

void ShortcutsModel::persistOverridesToLua()
{
    const QVariantMap overrides = storedOverrides();

    QString out;
    QTextStream stream(&out);
    stream << "-- Quasar Control Center - generated keybinds\n"
           << "-- Do not edit manually; the Shortcuts page overwrites this file.\n"
           << "-- Your own binds live in custom/keybinds.lua and are never touched.\n\n";

    for (auto it = overrides.constBegin(); it != overrides.constEnd(); ++it) {
        const QVariantMap entry = it.value().toMap();
        const QString dispatcher = entry.value(QStringLiteral("dispatcher")).toString();
        const QString arg = entry.value(QStringLiteral("arg")).toString();
        if (dispatcher.isEmpty())
            continue;
        stream << "hl.bind(" << luaString(it.key()) << ", "
               << luaDispatcher(dispatcher, arg) << ")\n";
    }

    const QString path = overridesPath();
    QDir().mkpath(QFileInfo(path).absolutePath());
    ensureHookSourcesOverrides();

    // Written through a temporary file so a crash cannot leave half a config (I7).
    const QString tmp = path + QStringLiteral(".tmp");
    QFile file(tmp);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text)) {
        emit bindingResult(false, tr("Could not write %1").arg(path));
        return;
    }
    file.write(out.toUtf8());
    file.close();
    QFile::remove(path);
    if (!QFile::rename(tmp, path))
        emit bindingResult(false, tr("Could not replace %1").arg(path));
}

} // namespace gf
