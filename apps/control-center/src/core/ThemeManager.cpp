#include "ThemeManager.h"

#include "DBusNotifier.h"
#include "ColorPaletteModel.h"
#include "HyprlandEffectsModel.h"
#include "JsonUtils.h"
#include "Paths.h"
#include "SettingsController.h"
#include "SettingsSchema.h"
#include "SettingsStore.h"
#include "WallpaperModel.h"

#include <QDir>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QLoggingCategory>
#include <QProcess>
#include <QRegularExpression>
#include <QUrl>

namespace gf {

Q_LOGGING_CATEGORY(lcThemes, "quasar.themes")

namespace {

// Built-ins are compiled in rather than installed as files: they must exist on
// a fresh account, and a user cannot delete themselves into a themeless state.
constexpr const char *kBuiltinsJson = R"JSON([
  {
    "id": "quasar",
    "name": "Quasar",
    "author": "Quasar",
    "description": "The default dark look.",
    "values": {
      "appearance.colorScheme": "dark",
      "appearance.accentColor": "#7CD9A2",
      "appearance.cornerRadius": 12,
      "appearance.font.interface": "Inter",
      "appearance.effects.blurEnabled": true,
      "appearance.effects.shadows": true,
      "appearance.effects.opacityInactive": 0.94,
      "windowManager.borderSize": 2,
      "windowManager.borderColorActive": "#7CD9A2",
      "windowManager.borderColorInactive": "#39423D",
      "windowManager.gapsIn": 6,
      "windowManager.gapsOut": 12,
      "windowManager.animations.enabled": true
    }
  },
  {
    "id": "quasar-light",
    "name": "Quasar Light",
    "author": "Quasar",
    "description": "Same shapes, daylight palette.",
    "values": {
      "appearance.colorScheme": "light",
      "appearance.accentColor": "#1E6B45",
      "appearance.cornerRadius": 12,
      "appearance.font.interface": "Inter",
      "appearance.effects.blurEnabled": true,
      "appearance.effects.shadows": true,
      "appearance.effects.opacityInactive": 1.0,
      "windowManager.borderSize": 2,
      "windowManager.borderColorActive": "#1E6B45",
      "windowManager.borderColorInactive": "#C0C9C3",
      "windowManager.gapsIn": 6,
      "windowManager.gapsOut": 12,
      "windowManager.animations.enabled": true
    }
  },
  {
    "id": "carbon",
    "name": "Carbon",
    "author": "Quasar",
    "description": "Neutral greys, square corners, no blur.",
    "values": {
      "appearance.colorScheme": "dark",
      "appearance.accentColor": "#8AB4F8",
      "appearance.cornerRadius": 2,
      "appearance.effects.blurEnabled": false,
      "appearance.effects.shadows": false,
      "appearance.effects.opacityInactive": 1.0,
      "windowManager.borderSize": 1,
      "windowManager.borderColorActive": "#8AB4F8",
      "windowManager.borderColorInactive": "#2A2E33",
      "windowManager.gapsIn": 2,
      "windowManager.gapsOut": 4,
      "windowManager.animations.enabled": false
    }
  },
  {
    "id": "ember",
    "name": "Ember",
    "author": "Quasar",
    "description": "Warm accents, generous gaps, soft shadows.",
    "values": {
      "appearance.colorScheme": "dark",
      "appearance.accentColor": "#FF8A65",
      "appearance.cornerRadius": 18,
      "appearance.effects.blurEnabled": true,
      "appearance.effects.blurPasses": 4,
      "appearance.effects.shadows": true,
      "appearance.effects.shadowRange": 30,
      "appearance.effects.opacityInactive": 0.9,
      "windowManager.borderSize": 3,
      "windowManager.borderColorActive": "#FF8A65",
      "windowManager.borderColorInactive": "#3B2A26",
      "windowManager.gapsIn": 10,
      "windowManager.gapsOut": 20,
      "windowManager.animations.enabled": true
    }
  }
])JSON";

QString localFile(const QString &url)
{
    return url.startsWith(QLatin1String("file:")) ? QUrl(url).toLocalFile() : url;
}

} // namespace

QStringList ThemeManager::ownedKeys()
{
    // Deliberately explicit. A theme that could write any key would be a
    // second configuration system with none of the schema guarantees.
    return {
        QStringLiteral("appearance.colorScheme"),
        QStringLiteral("appearance.accentSource"),
        QStringLiteral("appearance.accentColor"),
        QStringLiteral("appearance.cornerRadius"),
        QStringLiteral("appearance.font.interface"),
        QStringLiteral("appearance.font.monospace"),
        QStringLiteral("appearance.font.sizePt"),
        QStringLiteral("appearance.effects.blurEnabled"),
        QStringLiteral("appearance.effects.blurPasses"),
        QStringLiteral("appearance.effects.blurSize"),
        QStringLiteral("appearance.effects.shadows"),
        QStringLiteral("appearance.effects.shadowRange"),
        QStringLiteral("appearance.effects.opacityActive"),
        QStringLiteral("appearance.effects.opacityInactive"),
        QStringLiteral("windowManager.gapsIn"),
        QStringLiteral("windowManager.gapsOut"),
        QStringLiteral("windowManager.borderSize"),
        QStringLiteral("windowManager.borderColorActive"),
        QStringLiteral("windowManager.borderColorInactive"),
        QStringLiteral("windowManager.animations.enabled"),
        QStringLiteral("windowManager.animations.curve"),
    };
}

ThemeManager::ThemeManager(QObject *parent)
    : QAbstractListModel(parent)
{
    paths::ensureDir(paths::themesDir());
    m_watcher.addPath(paths::themesDir());
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { reload(); });

    // Someone else (D-Bus, a hand edit, an undo) can change the recorded theme;
    // the grid follows the settings file rather than caching its own idea.
    connect(SettingsStore::instance(), &SettingsStore::changed, this,
            [this](const QString &path, const QVariant &, const QVariant &, SettingsStore::Origin) {
                if (path == QLatin1String("appearance.theme"))
                    syncCurrentFromSettings();
            });

    reload();
}

ThemeManager *ThemeManager::global()
{
    static ThemeManager instance;
    return &instance;
}

ThemeManager *ThemeManager::create(QQmlEngine *, QJSEngine *)
{
    auto *manager = global();
    QQmlEngine::setObjectOwnership(manager, QQmlEngine::CppOwnership);
    return manager;
}

void ThemeManager::reload()
{
    beginResetModel();
    m_themes.clear();
    loadBuiltins();
    loadUserThemes();
    endResetModel();

    emit countChanged();
    syncCurrentFromSettings();
}

void ThemeManager::loadBuiltins()
{
    const QJsonArray array = QJsonDocument::fromJson(QByteArray(kBuiltinsJson)).array();
    for (const QJsonValue &value : array) {
        const QJsonObject object = value.toObject();
        Theme theme;
        theme.id = object.value(QStringLiteral("id")).toString();
        theme.name = object.value(QStringLiteral("name")).toString();
        theme.author = object.value(QStringLiteral("author")).toString();
        theme.description = object.value(QStringLiteral("description")).toString();
        theme.values = object.value(QStringLiteral("values")).toObject();
        theme.builtin = true;
        m_themes << theme;
    }
}

void ThemeManager::loadUserThemes()
{
    QDir dir(paths::themesDir());
    const auto files = dir.entryInfoList({QStringLiteral("*.json")}, QDir::Files, QDir::Name);

    for (const QFileInfo &file : files) {
        QString error;
        const QJsonObject object = json::readFile(file.absoluteFilePath(), &error);
        if (!error.isEmpty()) {
            qCWarning(lcThemes) << "ignoring" << file.fileName() << error;
            continue;
        }

        Theme theme;
        theme.id = object.value(QStringLiteral("id")).toString(file.completeBaseName());
        theme.name = object.value(QStringLiteral("name")).toString(theme.id);
        theme.author = object.value(QStringLiteral("author")).toString();
        theme.description = object.value(QStringLiteral("description")).toString();
        theme.wallpaper = object.value(QStringLiteral("wallpaper")).toString();
        theme.values = object.value(QStringLiteral("values")).toObject();
        theme.filePath = file.absoluteFilePath();

        // A user theme with a built-in's id would shadow it; rename instead of
        // silently replacing something the app promises to always have.
        if (indexOfTheme(theme.id) >= 0)
            theme.id += QStringLiteral("-user");

        m_themes << theme;
    }
}

void ThemeManager::syncCurrentFromSettings()
{
    const QString id =
        SettingsStore::instance()->value(QStringLiteral("appearance.theme")).toString();
    if (id == m_currentThemeId)
        return;

    m_currentThemeId = id;
    if (!m_themes.isEmpty())
        emit dataChanged(index(0), index(m_themes.size() - 1), {IsCurrentRole});
    emit currentThemeChanged();
}

int ThemeManager::indexOfTheme(const QString &themeId) const
{
    for (int i = 0; i < m_themes.size(); ++i) {
        if (m_themes.at(i).id == themeId)
            return i;
    }
    return -1;
}

bool ThemeManager::apply(const QString &themeId)
{
    const int row = indexOfTheme(themeId);
    if (row < 0) {
        emit error(tr("That theme is no longer available."));
        return false;
    }

    const Theme &theme = m_themes.at(row);
    const QStringList allowed = ownedKeys();
    const SettingsSchema &schema = SettingsSchema::instance();

    QVariantMap patch;
    for (auto it = theme.values.begin(); it != theme.values.end(); ++it) {
        const QString key = it.key();
        if (!allowed.contains(key)) {
            qCDebug(lcThemes) << theme.id << "tried to set unowned key" << key;
            continue;
        }
        if (!schema.contains(key)) {
            qCDebug(lcThemes) << theme.id << "references unknown key" << key;
            continue;
        }
        patch.insert(key, it.value().toVariant());
    }

    if (patch.isEmpty()) {
        emit error(tr("\u201c%1\u201d does not contain any usable settings.").arg(theme.name));
        return false;
    }

    patch.insert(QStringLiteral("appearance.theme"), theme.id);
    if (!theme.wallpaper.isEmpty()) {
        patch.insert(QStringLiteral("desktop.wallpaper.path"), theme.wallpaper);
        patch.insert(QStringLiteral("desktop.wallpaper.mode"), QStringLiteral("single"));
        WallpaperModel::applySwww(theme.wallpaper);
    }

    // One transaction: one undo entry, one debounced write, one broadcast.
    auto *controller = SettingsController::global();
    controller->beginTransaction(tr("Applied \u201c%1\u201d").arg(theme.name));
    controller->setMany(patch);
    controller->commitTransaction();

    // Push full compositor effects, borders, gaps, rounding and blur live
    HyprlandEffectsModel::global()->applyAllToHyprland();

    // Sync GTK dark/light mode
    const QString colorScheme = theme.values.value(QStringLiteral("appearance.colorScheme")).toString();
    if (!colorScheme.isEmpty()) {
        const bool isDark = (colorScheme != QLatin1String("light"));
        QProcess::startDetached(QStringLiteral("gsettings"), {
            QStringLiteral("set"),
            QStringLiteral("org.gnome.desktop.interface"),
            QStringLiteral("color-scheme"),
            isDark ? QStringLiteral("prefer-dark") : QStringLiteral("prefer-light")
        });
        QProcess::startDetached(QStringLiteral("gsettings"), {
            QStringLiteral("set"),
            QStringLiteral("org.gnome.desktop.interface"),
            QStringLiteral("gtk-theme"),
            isDark ? QStringLiteral("adw-gtk3-dark") : QStringLiteral("adw-gtk3")
        });
    }

    if (m_notifier)
        m_notifier->notifyThemeApplied(theme.id);

    qCInfo(lcThemes) << "applied" << theme.id << "with" << patch.size() << "keys";
    emit themeApplied(theme.id);
    return true;
}

QString ThemeManager::saveCurrentAs(const QString &name, const QString &author)
{
    const QString trimmed = name.trimmed();
    if (trimmed.isEmpty()) {
        emit error(tr("Give the theme a name first."));
        return {};
    }

    QString id = slugify(trimmed);
    if (id.isEmpty())
        id = QStringLiteral("theme");
    // Never overwrite a built-in or an existing file by accident.
    QString candidate = id;
    int suffix = 2;
    while (indexOfTheme(candidate) >= 0)
        candidate = id + QStringLiteral("-%1").arg(suffix++);

    QJsonObject values;
    auto *store = SettingsStore::instance();
    for (const QString &key : ownedKeys()) {
        const QVariant value = store->value(key);
        if (value.isValid())
            values.insert(key, QJsonValue::fromVariant(value));
    }

    QJsonObject object;
    object.insert(QStringLiteral("id"), candidate);
    object.insert(QStringLiteral("name"), trimmed);
    object.insert(QStringLiteral("author"), author.isEmpty() ? qgetenv("USER").constData() : author);
    object.insert(QStringLiteral("description"), QString());
    object.insert(QStringLiteral("version"), 1);
    object.insert(QStringLiteral("values"), values);

    const QString target =
        paths::themesDir() + QLatin1Char('/') + candidate + QStringLiteral(".json");
    if (!json::writeFileAtomically(target, object)) {
        emit error(tr("Could not write %1.").arg(target));
        return {};
    }

    reload();
    // Saving the current look also means you are now "on" that theme.
    SettingsController::global()->setValue(QStringLiteral("appearance.theme"), candidate);
    return candidate;
}

QString ThemeManager::importTheme(const QString &fileUrl)
{
    const QString source = localFile(fileUrl);
    QString readError;
    const QJsonObject object = json::readFile(source, &readError);
    if (!readError.isEmpty()) {
        emit error(tr("That file is not a valid theme: %1").arg(readError));
        return {};
    }
    if (!object.contains(QStringLiteral("values"))) {
        emit error(tr("That file has no \u201cvalues\u201d section."));
        return {};
    }

    const QString id = object.value(QStringLiteral("id"))
                           .toString(slugify(QFileInfo(source).completeBaseName()));
    QString candidate = id;
    int suffix = 2;
    while (indexOfTheme(candidate) >= 0)
        candidate = id + QStringLiteral("-%1").arg(suffix++);

    QJsonObject copy = object;
    copy.insert(QStringLiteral("id"), candidate);

    const QString target =
        paths::themesDir() + QLatin1Char('/') + candidate + QStringLiteral(".json");
    if (!json::writeFileAtomically(target, copy)) {
        emit error(tr("Could not import into %1.").arg(target));
        return {};
    }

    reload();
    return candidate;
}

bool ThemeManager::exportTheme(const QString &themeId, const QString &fileUrl)
{
    const int row = indexOfTheme(themeId);
    if (row < 0)
        return false;

    const Theme &theme = m_themes.at(row);
    QJsonObject object;
    object.insert(QStringLiteral("id"), theme.id);
    object.insert(QStringLiteral("name"), theme.name);
    object.insert(QStringLiteral("author"), theme.author);
    object.insert(QStringLiteral("description"), theme.description);
    object.insert(QStringLiteral("version"), 1);
    object.insert(QStringLiteral("values"), theme.values);
    if (!theme.wallpaper.isEmpty())
        object.insert(QStringLiteral("wallpaper"), theme.wallpaper);

    QString target = localFile(fileUrl);
    if (!target.endsWith(QLatin1String(".json")))
        target += QStringLiteral(".json");

    if (!json::writeFileAtomically(target, object)) {
        emit error(tr("Could not write %1.").arg(target));
        return false;
    }
    return true;
}

bool ThemeManager::removeTheme(const QString &themeId)
{
    const int row = indexOfTheme(themeId);
    if (row < 0)
        return false;

    const Theme &theme = m_themes.at(row);
    if (theme.builtin) {
        emit error(tr("Built-in themes cannot be deleted."));
        return false;
    }
    if (!QFile::remove(theme.filePath)) {
        emit error(tr("Could not delete %1.").arg(theme.filePath));
        return false;
    }

    // Deleting the applied theme leaves the settings exactly as they are; only
    // the label goes away. Nothing about your desktop should jump.
    if (m_currentThemeId == themeId)
        SettingsController::global()->setValue(QStringLiteral("appearance.theme"), QString());

    reload();
    return true;
}

QString ThemeManager::slugify(const QString &name)
{
    static const QRegularExpression nonWord(QStringLiteral("[^a-z0-9]+"));
    QString slug = name.toLower().replace(nonWord, QStringLiteral("-"));
    while (slug.startsWith(QLatin1Char('-')))
        slug.remove(0, 1);
    while (slug.endsWith(QLatin1Char('-')))
        slug.chop(1);
    return slug;
}

int ThemeManager::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_themes.size();
}

QVariant ThemeManager::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_themes.size())
        return {};

    const Theme &theme = m_themes.at(index.row());
    const auto value = [&theme](const char *key) {
        return theme.values.value(QLatin1String(key));
    };

    switch (role) {
    case ThemeIdRole:
        return theme.id;
    case NameRole:
        return theme.name;
    case AuthorRole:
        return theme.author;
    case DescriptionRole:
        return theme.description;
    case AccentRole:
        return value("appearance.accentColor").toString(QStringLiteral("#7CD9A2"));
    case SurfaceRole:
        // Cards preview light/dark without shipping a palette per theme.
        return value("appearance.colorScheme").toString() == QLatin1String("light")
            ? QStringLiteral("#F7FAF7")
            : QStringLiteral("#101413");
    case IsDarkRole:
        return value("appearance.colorScheme").toString() != QLatin1String("light");
    case IsBuiltinRole:
        return theme.builtin;
    case IsCurrentRole:
        return theme.id == m_currentThemeId;
    case FilePathRole:
        return theme.filePath;
    case WallpaperRole:
        return theme.wallpaper;
    case KeyCountRole:
        return theme.values.size();
    default:
        return {};
    }
}

QHash<int, QByteArray> ThemeManager::roleNames() const
{
    return {
        {ThemeIdRole, "themeId"},
        {NameRole, "name"},
        {AuthorRole, "author"},
        {DescriptionRole, "description"},
        {AccentRole, "accent"},
        {SurfaceRole, "surface"},
        {IsDarkRole, "isDark"},
        {IsBuiltinRole, "isBuiltin"},
        {IsCurrentRole, "isCurrent"},
        {FilePathRole, "filePath"},
        {WallpaperRole, "wallpaper"},
        {KeyCountRole, "keyCount"},
    };
}

} // namespace gf
