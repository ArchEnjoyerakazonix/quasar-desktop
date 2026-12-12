#include "IconThemeModel.h"
#include <QCoreApplication>
#include "SettingsStore.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLoggingCategory>
#include <QProcess>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>
#include <QTextStream>
#include <QtConcurrent>
#include <QPainter>
#include <QThreadPool>

Q_LOGGING_CATEGORY(lcIconTheme, "quasar.icontheme")

namespace gf {

namespace {

/// Finds `generate_cursor_theme.py` wherever this build put it: the installed
/// data directory, next to the executable, or -- for a build straight from the
/// source tree -- the path baked in at configure time.
QString cursorThemeScriptPath()
{
    const QString name = QStringLiteral("scripts/generate_cursor_theme.py");

    const QByteArray override = qgetenv("QUASAR_CURSOR_SCRIPT");
    if (!override.isEmpty() && QFile::exists(QString::fromLocal8Bit(override)))
        return QString::fromLocal8Bit(override);

    const QString installed = QStandardPaths::locate(QStandardPaths::AppDataLocation, name);
    if (!installed.isEmpty())
        return installed;

    const QString nearBinary = QCoreApplication::applicationDirPath()
                               + QStringLiteral("/../share/quasar/") + name;
    if (QFile::exists(nearBinary))
        return QFileInfo(nearBinary).absoluteFilePath();

#ifdef GF_SOURCE_SCRIPTS_DIR
    const QString fromSource = QStringLiteral(GF_SOURCE_SCRIPTS_DIR "/generate_cursor_theme.py");
    if (QFile::exists(fromSource))
        return fromSource;
#endif

    return {};
}

} // namespace

IconThemeModel *IconThemeModel::instance()
{
    static IconThemeModel model;
    return &model;
}

IconThemeModel *IconThemeModel::create(QQmlEngine *, QJSEngine *)
{
    return instance();
}

IconThemeModel::IconThemeModel(QObject *parent)
    : QObject(parent)
{
    m_customCursorDebounceTimer.setSingleShot(true);
    m_customCursorDebounceTimer.setInterval(120);
    connect(&m_customCursorDebounceTimer, &QTimer::timeout, this, [this]() {
        doGenerateCustomCursorAsync();
    });

    loadFromSettings();
    scanThemes();

    auto *store = SettingsStore::instance();
    if (store) {
        connect(store, &SettingsStore::changed, this,
                [this](const QString &path, const QVariant &, const QVariant &newValue, SettingsStore::Origin origin) {
                    if (origin == SettingsStore::Origin::Ui) {
                        return;
                    }

                    if (path == QLatin1String("appearance.iconTheme")) {
                        const QString theme = newValue.toString();
                        if (!theme.isEmpty() && theme != m_currentIconTheme) {
                            m_currentIconTheme = theme;
                            updateCurrentFlags();
                            emit iconThemeChanged();
                        }
                    } else if (path == QLatin1String("appearance.cursorTheme")) {
                        const QString theme = newValue.toString();
                        if (!theme.isEmpty() && theme != m_currentCursorTheme) {
                            m_currentCursorTheme = theme;
                            updateCurrentFlags();
                            emit cursorThemeChanged();
                        }
                    } else if (path == QLatin1String("appearance.presetCursorTheme")) {
                        const QString theme = newValue.toString();
                        if (!theme.isEmpty() && theme != m_presetCursorTheme) {
                            m_presetCursorTheme = theme;
                            emit presetCursorThemeChanged();
                        }
                    } else if (path == QLatin1String("appearance.cursorSize")) {
                        const int sz = qBound(16, newValue.toInt(), 64);
                        if (sz != m_cursorSize) {
                            m_cursorSize = sz;
                            emit cursorSizeChanged();
                        }
                    } else if (path == QLatin1String("appearance.cursorShape")) {
                        const QString s = newValue.toString();
                        if (!s.isEmpty() && s != m_cursorShape) {
                            m_cursorShape = s;
                            emit customCursorChanged();
                        }
                    } else if (path == QLatin1String("appearance.cursorFillColor")) {
                        const QString c = newValue.toString();
                        if (!c.isEmpty() && c != m_cursorFillColor) {
                            m_cursorFillColor = c;
                            emit customCursorChanged();
                        }
                    } else if (path == QLatin1String("appearance.cursorOutlineColor")) {
                        const QString c = newValue.toString();
                        if (!c.isEmpty() && c != m_cursorOutlineColor) {
                            m_cursorOutlineColor = c;
                            emit customCursorChanged();
                        }
                    }
                });
    }
}

void IconThemeModel::loadFromSettings()
{
    auto *store = SettingsStore::instance();
    if (!store) {
        m_currentIconTheme = QStringLiteral("Papirus-Dark");
        m_currentCursorTheme = QStringLiteral("Bibata-Modern-Classic");
        m_presetCursorTheme = QStringLiteral("Bibata-Modern-Classic");
        m_cursorSize = 24;
        return;
    }

    const QVariant iconVal = store->value(QStringLiteral("appearance.iconTheme"));
    m_currentIconTheme = iconVal.isValid() && !iconVal.toString().isEmpty()
        ? iconVal.toString()
        : QStringLiteral("Papirus-Dark");

    const QVariant cursorVal = store->value(QStringLiteral("appearance.cursorTheme"));
    m_currentCursorTheme = cursorVal.isValid() && !cursorVal.toString().isEmpty()
        ? cursorVal.toString()
        : QStringLiteral("Bibata-Modern-Classic");

    const QVariant presetVal = store->value(QStringLiteral("appearance.presetCursorTheme"));
    if (presetVal.isValid() && !presetVal.toString().isEmpty() && presetVal.toString() != QStringLiteral("Quasar-Custom")) {
        m_presetCursorTheme = presetVal.toString();
    } else if (m_currentCursorTheme != QStringLiteral("Quasar-Custom")) {
        m_presetCursorTheme = m_currentCursorTheme;
    } else {
        m_presetCursorTheme = QStringLiteral("Bibata-Modern-Classic");
    }

    const QVariant sizeVal = store->value(QStringLiteral("appearance.cursorSize"));
    m_cursorSize = sizeVal.isValid() && sizeVal.toInt() > 0 ? qBound(16, sizeVal.toInt(), 64) : 24;

    const QVariant shapeVal = store->value(QStringLiteral("appearance.cursorShape"));
    if (shapeVal.isValid() && !shapeVal.toString().isEmpty()) {
        m_cursorShape = shapeVal.toString();
    }
    const QVariant fillVal = store->value(QStringLiteral("appearance.cursorFillColor"));
    if (fillVal.isValid() && !fillVal.toString().isEmpty()) {
        m_cursorFillColor = fillVal.toString();
    }
    const QVariant outlineVal = store->value(QStringLiteral("appearance.cursorOutlineColor"));
    if (outlineVal.isValid() && !outlineVal.toString().isEmpty()) {
        m_cursorOutlineColor = outlineVal.toString();
    }
}

void IconThemeModel::scanThemes()
{
    m_isScanning = true;
    emit scanningChanged();

    const QStringList searchDirs = {
        QDir::homePath() + QStringLiteral("/.icons"),
        QDir::homePath() + QStringLiteral("/.local/share/icons"),
        QStringLiteral("/usr/local/share/icons"),
        QStringLiteral("/usr/share/icons")
    };

    QMap<QString, ThemeInfo> foundIcons;
    QMap<QString, ThemeInfo> foundCursors;

    for (const QString &dirPath : searchDirs) {
        const QDir baseDir(dirPath);
        if (!baseDir.exists()) {
            continue;
        }

        const QFileInfoList entries = baseDir.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot);
        for (const QFileInfo &entry : entries) {
            const QString folderName = entry.fileName();
            if (folderName == QLatin1String("default") || folderName == QLatin1String("locolor") || folderName.compare(QLatin1String("Quasar-Custom"), Qt::CaseInsensitive) == 0) {
                continue;
            }

            const QString themeIndexPath = entry.absoluteFilePath() + QStringLiteral("/index.theme");
            const bool hasIndexTheme = QFile::exists(themeIndexPath);
            const bool hasCursorsDir = QDir(entry.absoluteFilePath() + QStringLiteral("/cursors")).exists();

            if (!hasIndexTheme && !hasCursorsDir) {
                continue;
            }

            QString name = folderName;
            QString comment;
            QString inherits;
            bool hidden = false;
            bool hasDirectories = false;

            if (hasIndexTheme) {
                QSettings settings(themeIndexPath, QSettings::IniFormat);
                settings.beginGroup(QStringLiteral("Icon Theme"));
                name = settings.value(QStringLiteral("Name"), folderName).toString();
                comment = settings.value(QStringLiteral("Comment")).toString();
                inherits = settings.value(QStringLiteral("Inherits")).toString();
                hidden = settings.value(QStringLiteral("Hidden"), false).toBool();
                hasDirectories = settings.contains(QStringLiteral("Directories"));
                settings.endGroup();
            }

            if (hidden) {
                continue;
            }

            ThemeInfo info;
            info.id = folderName;
            info.name = name.isEmpty() ? folderName : name;
            info.comment = comment;
            info.inherits = inherits;
            info.path = entry.absoluteFilePath();

            if (hasCursorsDir) {
                info.isCursor = true;
                if (!foundCursors.contains(folderName)) {
                    foundCursors.insert(folderName, info);
                }
            }

            // An icon theme has index.theme with Directories or typical icon subfolders
            if (hasDirectories || (!hasCursorsDir && hasIndexTheme)) {
                info.isIcon = true;
                if (!foundIcons.contains(folderName)) {
                    foundIcons.insert(folderName, info);
                }
            }
        }
    }

    // Fallbacks if system scanning returned empty (e.g. isolated container)
    if (foundIcons.isEmpty()) {
        const QStringList iconFallbacks = {
            QStringLiteral("Papirus-Dark"),
            QStringLiteral("Papirus"),
            QStringLiteral("Tela-circle-dark"),
            QStringLiteral("Breeze-Dark"),
            QStringLiteral("Adwaita"),
            QStringLiteral("hicolor")
        };
        for (const QString &id : iconFallbacks) {
            ThemeInfo info;
            info.id = id;
            info.name = id;
            info.isIcon = true;
            foundIcons.insert(id, info);
        }
    }

    if (foundCursors.isEmpty()) {
        const QStringList cursorFallbacks = {
            QStringLiteral("Bibata-Modern-Classic"),
            QStringLiteral("Bibata-Modern-Ice"),
            QStringLiteral("Capitaine Cursors"),
            QStringLiteral("Breeze"),
            QStringLiteral("Adwaita")
        };
        for (const QString &id : cursorFallbacks) {
            ThemeInfo info;
            info.id = id;
            info.name = id;
            info.isCursor = true;
            foundCursors.insert(id, info);
        }
    }

    // Convert to QVariantList
    QVariantList iconList;
    for (auto it = foundIcons.constBegin(); it != foundIcons.constEnd(); ++it) {
        QVariantMap map;
        map.insert(QStringLiteral("id"), it.value().id);
        map.insert(QStringLiteral("name"), it.value().name);
        map.insert(QStringLiteral("comment"), it.value().comment);
        map.insert(QStringLiteral("inherits"), it.value().inherits);
        map.insert(QStringLiteral("isCurrent"), it.value().id == m_currentIconTheme || it.value().name == m_currentIconTheme);
        iconList.append(map);
    }

    QVariantList cursorList;
    for (auto it = foundCursors.constBegin(); it != foundCursors.constEnd(); ++it) {
        QVariantMap map;
        map.insert(QStringLiteral("id"), it.value().id);
        map.insert(QStringLiteral("name"), it.value().name);
        map.insert(QStringLiteral("comment"), it.value().comment);
        map.insert(QStringLiteral("inherits"), it.value().inherits);
        map.insert(QStringLiteral("isCurrent"), it.value().id == m_currentCursorTheme || it.value().name == m_currentCursorTheme);
        cursorList.append(map);
    }

    m_iconThemes = iconList;
    m_cursorThemes = cursorList;

    m_isScanning = false;
    emit scanningChanged();
    emit themesScanned();
}

void IconThemeModel::updateCurrentFlags()
{
    for (int i = 0; i < m_iconThemes.size(); ++i) {
        QVariantMap map = m_iconThemes[i].toMap();
        const QString id = map.value(QStringLiteral("id")).toString();
        const QString name = map.value(QStringLiteral("name")).toString();
        map.insert(QStringLiteral("isCurrent"), id == m_currentIconTheme || name == m_currentIconTheme);
        m_iconThemes[i] = map;
    }

    for (int i = 0; i < m_cursorThemes.size(); ++i) {
        QVariantMap map = m_cursorThemes[i].toMap();
        const QString id = map.value(QStringLiteral("id")).toString();
        const QString name = map.value(QStringLiteral("name")).toString();
        map.insert(QStringLiteral("isCurrent"), id == m_currentCursorTheme || name == m_currentCursorTheme);
        m_cursorThemes[i] = map;
    }

    emit themesScanned();
}

QStringList IconThemeModel::installedIconThemes() const
{
    QStringList result;
    for (const QVariant &item : m_iconThemes) {
        result.append(item.toMap().value(QStringLiteral("name")).toString());
    }
    return result;
}

QStringList IconThemeModel::installedCursorThemes() const
{
    QStringList result;
    for (const QVariant &item : m_cursorThemes) {
        result.append(item.toMap().value(QStringLiteral("name")).toString());
    }
    return result;
}

void IconThemeModel::setIconTheme(const QString &theme)
{
    if (theme.isEmpty() || theme == m_currentIconTheme) {
        return;
    }

    m_currentIconTheme = theme;
    updateCurrentFlags();
    emit iconThemeChanged();

    auto *store = SettingsStore::instance();
    if (store) {
        store->setValue(QStringLiteral("appearance.iconTheme"), theme);
    }

    applyIconTheme(theme);
}

void IconThemeModel::setCursorTheme(const QString &theme)
{
    if (theme.isEmpty()) {
        return;
    }

    if (theme != QStringLiteral("Quasar-Custom")) {
        m_presetCursorTheme = theme;
        emit presetCursorThemeChanged();
        auto *store = SettingsStore::instance();
        if (store) {
            store->setValue(QStringLiteral("appearance.presetCursorTheme"), theme);
        }
    }

    const bool changed = (theme != m_currentCursorTheme);
    m_currentCursorTheme = theme;
    if (changed) {
        updateCurrentFlags();
        emit cursorThemeChanged();
        auto *store = SettingsStore::instance();
        if (store) {
            store->setValue(QStringLiteral("appearance.cursorTheme"), theme);
        }
    }

    applyCursor(theme, m_cursorSize);
}

void IconThemeModel::setIsCustomCursor(bool custom)
{
    if (custom) {
        applyCustomCursor();
    } else {
        const QString fallback = (m_presetCursorTheme.isEmpty() || m_presetCursorTheme == QStringLiteral("Quasar-Custom"))
            ? QStringLiteral("Bibata-Modern-Classic")
            : m_presetCursorTheme;
        setCursorTheme(fallback);
    }
}

void IconThemeModel::setPresetCursorTheme(const QString &theme)
{
    if (theme.isEmpty() || theme == QStringLiteral("Quasar-Custom")) return;
    m_presetCursorTheme = theme;
    emit presetCursorThemeChanged();
    auto *store = SettingsStore::instance();
    if (store) {
        store->setValue(QStringLiteral("appearance.presetCursorTheme"), theme);
    }
    if (!isCustomCursor()) {
        setCursorTheme(theme);
    }
}

void IconThemeModel::setCursorSize(int size)
{
    const int clamped = qBound(16, size, 64);
    m_cursorSize = clamped;
    emit cursorSizeChanged();

    auto *store = SettingsStore::instance();
    if (store) {
        store->setValue(QStringLiteral("appearance.cursorSize"), clamped);
    }

    applyCursor(m_currentCursorTheme, clamped);
}

void IconThemeModel::setCursor(const QString &theme, int size)
{
    const int clamped = qBound(16, size, 64);
    bool changed = false;

    if (!theme.isEmpty() && theme != m_currentCursorTheme) {
        m_currentCursorTheme = theme;
        changed = true;
        emit cursorThemeChanged();
    }

    if (clamped != m_cursorSize) {
        m_cursorSize = clamped;
        changed = true;
        emit cursorSizeChanged();
    }

    if (changed) {
        updateCurrentFlags();
        auto *store = SettingsStore::instance();
        if (store) {
            store->setValue(QStringLiteral("appearance.cursorTheme"), m_currentCursorTheme);
            store->setValue(QStringLiteral("appearance.cursorSize"), m_cursorSize);
        }
    }
    applyCursor(m_currentCursorTheme, m_cursorSize);
}

void IconThemeModel::applyCursor(const QString &theme, int size)
{
    // 1. Live compositor update via hyprctl
    const QString hyprctl = QStandardPaths::findExecutable(QStringLiteral("hyprctl"));
    if (!hyprctl.isEmpty()) {
        QProcess::startDetached(hyprctl, {
            QStringLiteral("setcursor"),
            theme,
            QString::number(size)
        });
    }

    // 2. Write ~/.icons/default/index.theme
    writeDefaultCursorThemeFile(theme);

    // 3. Write GTK 3.0 / 4.0 settings.ini
    writeGtkSettings(theme, size, m_currentIconTheme);

    // 4. Sync gsettings
    syncGsettingsCursor(theme, size);

    // 5. Update user environment for child processes
    qputenv("XCURSOR_THEME", theme.toUtf8());
    qputenv("XCURSOR_SIZE", QByteArray::number(size));

    const QString systemctl = QStandardPaths::findExecutable(QStringLiteral("systemctl"));
    if (!systemctl.isEmpty()) {
        QProcess::startDetached(systemctl, {
            QStringLiteral("--user"),
            QStringLiteral("import-environment"),
            QStringLiteral("XCURSOR_THEME"),
            QStringLiteral("XCURSOR_SIZE")
        });
    }
}


void IconThemeModel::applyIconTheme(const QString &theme)
{
    // 1. Write GTK 3.0 / 4.0 settings.ini
    writeGtkSettings(m_currentCursorTheme, m_cursorSize, theme);

    // 2. Sync gsettings
    syncGsettingsIcon(theme);

    // 3. Update Quickshell app_icons cache
    regenerateAppIconCache();
}

void IconThemeModel::writeDefaultCursorThemeFile(const QString &theme)
{
    const QString defaultDir = QDir::homePath() + QStringLiteral("/.icons/default");
    QDir().mkpath(defaultDir);

    const QString targetFile = defaultDir + QStringLiteral("/index.theme");
    QSaveFile file(targetFile);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text)) {
        qCWarning(lcIconTheme) << "Could not open ~/.icons/default/index.theme for writing:" << file.errorString();
        return;
    }

    QTextStream out(&file);
    out << "[Icon Theme]\n";
    out << "Name=Default\n";
    out << "Comment=Default Cursor Theme\n";
    out << "Inherits=" << theme << "\n";

    if (!file.commit()) {
        qCWarning(lcIconTheme) << "Failed to commit ~/.icons/default/index.theme:" << file.errorString();
    }
}

void IconThemeModel::writeGtkSettings(const QString &cursorTheme, int cursorSize, const QString &iconTheme)
{
    const QStringList gtkDirs = {
        QDir::homePath() + QStringLiteral("/.config/gtk-3.0"),
        QDir::homePath() + QStringLiteral("/.config/gtk-4.0")
    };

    for (const QString &dirPath : gtkDirs) {
        QDir().mkpath(dirPath);
        const QString filePath = dirPath + QStringLiteral("/settings.ini");

        QStringList lines;
        bool inSettingsGroup = false;
        bool hasCursorTheme = false;
        bool hasCursorSize = false;
        bool hasIconTheme = false;

        QFile readFile(filePath);
        if (readFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
            QTextStream in(&readFile);
            while (!in.atEnd()) {
                QString line = in.readLine();
                QString trimmed = line.trimmed();

                if (trimmed.startsWith(QLatin1Char('[')) && trimmed.endsWith(QLatin1Char(']'))) {
                    if (inSettingsGroup) {
                        // Before leaving [Settings], append any missing keys
                        if (!hasCursorTheme) lines.append(QStringLiteral("gtk-cursor-theme-name=%1").arg(cursorTheme));
                        if (!hasCursorSize) lines.append(QStringLiteral("gtk-cursor-theme-size=%1").arg(cursorSize));
                        if (!hasIconTheme) lines.append(QStringLiteral("gtk-icon-theme-name=%1").arg(iconTheme));
                    }
                    inSettingsGroup = (trimmed == QLatin1String("[Settings]"));
                } else if (inSettingsGroup) {
                    if (trimmed.startsWith(QLatin1String("gtk-cursor-theme-name="))) {
                        line = QStringLiteral("gtk-cursor-theme-name=%1").arg(cursorTheme);
                        hasCursorTheme = true;
                    } else if (trimmed.startsWith(QLatin1String("gtk-cursor-theme-size="))) {
                        line = QStringLiteral("gtk-cursor-theme-size=%1").arg(cursorSize);
                        hasCursorSize = true;
                    } else if (trimmed.startsWith(QLatin1String("gtk-icon-theme-name="))) {
                        line = QStringLiteral("gtk-icon-theme-name=%1").arg(iconTheme);
                        hasIconTheme = true;
                    }
                }
                lines.append(line);
            }
            readFile.close();
        }

        if (!lines.contains(QStringLiteral("[Settings]"))) {
            lines.prepend(QStringLiteral("[Settings]"));
            inSettingsGroup = true;
        }

        if (!hasCursorTheme) lines.append(QStringLiteral("gtk-cursor-theme-name=%1").arg(cursorTheme));
        if (!hasCursorSize) lines.append(QStringLiteral("gtk-cursor-theme-size=%1").arg(cursorSize));
        if (!hasIconTheme) lines.append(QStringLiteral("gtk-icon-theme-name=%1").arg(iconTheme));

        QSaveFile saveFile(filePath);
        if (saveFile.open(QIODevice::WriteOnly | QIODevice::Text)) {
            QTextStream out(&saveFile);
            for (const QString &l : lines) {
                out << l << "\n";
            }
            saveFile.commit();
        }
    }
}

void IconThemeModel::syncGsettingsCursor(const QString &theme, int size)
{
    const QString gsettings = QStandardPaths::findExecutable(QStringLiteral("gsettings"));
    if (gsettings.isEmpty()) {
        return;
    }

    QProcess::startDetached(gsettings, {
        QStringLiteral("set"),
        QStringLiteral("org.gnome.desktop.interface"),
        QStringLiteral("cursor-theme"),
        theme
    });

    QProcess::startDetached(gsettings, {
        QStringLiteral("set"),
        QStringLiteral("org.gnome.desktop.interface"),
        QStringLiteral("cursor-size"),
        QString::number(size)
    });
}

void IconThemeModel::syncGsettingsIcon(const QString &theme)
{
    const QString gsettings = QStandardPaths::findExecutable(QStringLiteral("gsettings"));
    if (gsettings.isEmpty()) {
        return;
    }

    QProcess::startDetached(gsettings, {
        QStringLiteral("set"),
        QStringLiteral("org.gnome.desktop.interface"),
        QStringLiteral("icon-theme"),
        theme
    });
}

QString IconThemeModel::themeIconPath(const QString &themeName, const QString &iconName)
{
    return instance()->resolveIcon(themeName, QStringList{iconName});
}

QString IconThemeModel::resolveIcon(const QString &themeName, const QVariant &candidateNames) const
{
    QStringList names;
    if (candidateNames.typeId() == QMetaType::QStringList) {
        names = candidateNames.toStringList();
    } else if (candidateNames.typeId() == QMetaType::QVariantList) {
        for (const auto &v : candidateNames.toList()) {
            names.append(v.toString());
        }
    } else {
        names.append(candidateNames.toString());
    }

    // Build inheritance chain preserving strict priority order
    QStringList chain;
    chain.append(themeName);
    QStringList orderedThemes;

    while (!chain.isEmpty()) {
        const QString curr = chain.takeFirst();
        if (orderedThemes.contains(curr)) {
            continue;
        }
        orderedThemes.append(curr);

        if (curr.startsWith(QLatin1String("Papirus")) && !orderedThemes.contains(QStringLiteral("Papirus")) && !chain.contains(QStringLiteral("Papirus"))) {
            chain.append(QStringLiteral("Papirus"));
        }

        const QStringList checkBases = {
            QDir::homePath() + QStringLiteral("/.icons/") + curr,
            QDir::homePath() + QStringLiteral("/.local/share/icons/") + curr,
            QStringLiteral("/usr/share/icons/") + curr
        };

        for (const QString &base : checkBases) {
            const QString idxPath = base + QStringLiteral("/index.theme");
            if (QFile::exists(idxPath)) {
                QSettings settings(idxPath, QSettings::IniFormat);
                settings.beginGroup(QStringLiteral("Icon Theme"));
                const QString inh = settings.value(QStringLiteral("Inherits")).toString();
                settings.endGroup();
                for (const QString &part : inh.split(QLatin1Char(','), Qt::SkipEmptyParts)) {
                    const QString trimmed = part.trimmed();
                    if (!trimmed.isEmpty() && !orderedThemes.contains(trimmed) && !chain.contains(trimmed)) {
                        chain.append(trimmed);
                    }
                }
                break;
            }
        }
    }

    if (!orderedThemes.contains(QStringLiteral("hicolor"))) {
        orderedThemes.append(QStringLiteral("hicolor"));
    }

    const QStringList contexts = {
        QStringLiteral("places"),
        QStringLiteral("apps"),
        QStringLiteral("categories"),
        QStringLiteral("devices"),
        QStringLiteral("preferences"),
        QStringLiteral("status"),
        QStringLiteral("actions"),
        QStringLiteral("mimetypes"),
        QStringLiteral("")
    };

    const QStringList sizes = {
        QStringLiteral("scalable"),
        QStringLiteral("64x64"),
        QStringLiteral("48x48"),
        QStringLiteral("32x32"),
        QStringLiteral("24x24"),
        QStringLiteral("22x22"),
        QStringLiteral("16x16"),
        QStringLiteral("64"),
        QStringLiteral("48"),
        QStringLiteral("32"),
        QStringLiteral("24"),
        QStringLiteral("22"),
        QStringLiteral("16")
    };

    const QStringList extensions = { QStringLiteral(".svg"), QStringLiteral(".png") };

    // Search through inherited themes in resolution order
    for (const QString &theme : orderedThemes) {
        const QStringList themeBases = {
            QDir::homePath() + QStringLiteral("/.icons/") + theme,
            QDir::homePath() + QStringLiteral("/.local/share/icons/") + theme,
            QStringLiteral("/usr/share/icons/") + theme
        };

        for (const QString &themeDir : themeBases) {
            if (!QDir(themeDir).exists()) {
                continue;
            }

            for (const QString &name : names) {
                if (name.isEmpty()) continue;

                // Search structured layouts:
                // Pattern A: themeDir/sz/ctx/ (e.g. Papirus, HighContrast)
                // Pattern B: themeDir/ctx/sz/ (e.g. Breeze, Breeze-Dark)
                // Pattern C: themeDir/sz/ or themeDir/ctx/
                for (const QString &sz : sizes) {
                    for (const QString &ctx : contexts) {
                        QStringList prefixes;
                        if (!ctx.isEmpty()) {
                            prefixes.append(QStringLiteral("%1/%2/%3/").arg(themeDir, sz, ctx));
                            prefixes.append(QStringLiteral("%1/%2/%3/").arg(themeDir, ctx, sz));
                        } else {
                            prefixes.append(QStringLiteral("%1/%2/").arg(themeDir, sz));
                        }

                        for (const QString &prefix : prefixes) {
                            for (const QString &ext : extensions) {
                                const QString cand = prefix + name + ext;
                                if (QFile::exists(cand)) {
                                    return QStringLiteral("file://") + cand;
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Fallback: search /usr/share/pixmaps
    for (const QString &name : names) {
        for (const QString &ext : extensions) {
            const QString cand = QStringLiteral("/usr/share/pixmaps/") + name + ext;
            if (QFile::exists(cand)) {
                return QStringLiteral("file://") + cand;
            }
        }
    }

    return QString();
}

QString IconThemeModel::cursorPreviewPath(const QString &cursorTheme, int size)
{
    const int targetSize = qBound(16, size, 64);
    if (cursorTheme == QLatin1String("Quasar-Custom")) {
        return customCursorPreviewPath(m_cursorShape, m_cursorFillColor, m_cursorOutlineColor, targetSize);
    }
    const QString cacheDir = QDir::homePath() + QStringLiteral("/.cache/quasar/cursors");
    QDir().mkpath(cacheDir);

    const QString cachedPng = QStringLiteral("%1/%2_%3.png").arg(cacheDir, cursorTheme, QString::number(targetSize));
    if (QFile::exists(cachedPng) && QFileInfo(cachedPng).size() > 0) {
        return QStringLiteral("file://") + cachedPng;
    }

    QStringList themeNames;
    themeNames.append(cursorTheme);
    for (const QVariant &item : m_cursorThemes) {
        QVariantMap map = item.toMap();
        if (map.value(QStringLiteral("id")).toString() == cursorTheme || map.value(QStringLiteral("name")).toString() == cursorTheme) {
            themeNames.append(map.value(QStringLiteral("id")).toString());
            themeNames.append(map.value(QStringLiteral("name")).toString());
        }
    }
    themeNames.removeDuplicates();

    QStringList searchDirs;
    for (const QString &tn : themeNames) {
        searchDirs << QDir::homePath() + QStringLiteral("/.icons/") + tn + QStringLiteral("/cursors")
                   << QDir::homePath() + QStringLiteral("/.local/share/icons/") + tn + QStringLiteral("/cursors")
                   << QStringLiteral("/usr/share/icons/") + tn + QStringLiteral("/cursors");
    }

    const QStringList candidateFiles = {
        QStringLiteral("left_ptr"),
        QStringLiteral("default"),
        QStringLiteral("arrow"),
        QStringLiteral("pointer")
    };

    QString foundCursorFile;
    for (const QString &dir : searchDirs) {
        if (!QDir(dir).exists()) continue;
        for (const QString &cand : candidateFiles) {
            const QString path = dir + QLatin1Char('/') + cand;
            if (QFile::exists(path)) {
                foundCursorFile = path;
                break;
            }
        }
        if (!foundCursorFile.isEmpty()) break;
    }

    if (foundCursorFile.isEmpty()) {
        return QString();
    }

    // Parse Xcursor binary
    QFile file(foundCursorFile);
    if (!file.open(QIODevice::ReadOnly)) {
        return QString();
    }
    const QByteArray data = file.readAll();
    file.close();

    if (data.size() < 16) {
        return QString();
    }

    const uchar *bytes = reinterpret_cast<const uchar *>(data.constData());
    const quint32 magic = *reinterpret_cast<const quint32 *>(bytes);
    if (magic != 0x72756358) { // 'Xcur'
        return QString();
    }

    const quint32 ntoc = *reinterpret_cast<const quint32 *>(bytes + 12);
    quint32 bestOffset = 0;
    int minDiff = 999999;

    quint32 pos = 16;
    for (quint32 i = 0; i < ntoc && (pos + 12 <= static_cast<quint32>(data.size())); ++i) {
        const quint32 type = *reinterpret_cast<const quint32 *>(bytes + pos);
        const quint32 subtype = *reinterpret_cast<const quint32 *>(bytes + pos + 4);
        const quint32 offset = *reinterpret_cast<const quint32 *>(bytes + pos + 8);
        pos += 12;

        if (type == 0xfffd0002) { // XCURSOR_IMAGE_TYPE
            int diff = std::abs(static_cast<int>(subtype) - targetSize);
            if (diff < minDiff) {
                minDiff = diff;
                bestOffset = offset;
            }
        }
    }

    if (bestOffset > 0 && bestOffset + 36 <= static_cast<quint32>(data.size())) {
        const quint32 width = *reinterpret_cast<const quint32 *>(bytes + bestOffset + 16);
        const quint32 height = *reinterpret_cast<const quint32 *>(bytes + bestOffset + 20);
        const quint32 pixelBytes = width * height * 4;

        if (bestOffset + 36 + pixelBytes <= static_cast<quint32>(data.size())) {
            const uchar *pixelData = bytes + bestOffset + 36;
            // Xcursor stores BGRA/ARGB 32-bit premultiplied
            QImage img(pixelData, width, height, width * 4, QImage::Format_ARGB32_Premultiplied);
            if (!img.isNull()) {
                QImage copy = img.copy();
                if (copy.save(cachedPng, "PNG")) {
                    return QStringLiteral("file://") + cachedPng;
                }
            }
        }
    }

    return QString();
}

void IconThemeModel::regenerateAppIconCache()
{
    const QString currentTheme = m_currentIconTheme;

    // Run asynchronously in thread pool so UI never freezes
    QtConcurrent::run([currentTheme]() {
        const QStringList themeBases = {
            QDir::homePath() + QStringLiteral("/.icons"),
            QDir::homePath() + QStringLiteral("/.local/share/icons"),
            QStringLiteral("/usr/share/icons"),
            QStringLiteral("/usr/share/pixmaps")
        };

        // 1. Build inheritance chain
        QStringList chain;
        chain.append(currentTheme);
        QSet<QString> visited;

        while (!chain.isEmpty()) {
            const QString curr = chain.takeFirst();
            if (visited.contains(curr)) continue;
            visited.insert(curr);

            if (curr.startsWith(QLatin1String("Papirus")) && !visited.contains(QStringLiteral("Papirus")) && !chain.contains(QStringLiteral("Papirus"))) {
                chain.append(QStringLiteral("Papirus"));
            }

            for (const QString &parentDir : themeBases) {
                const QString idxPath = parentDir + QLatin1Char('/') + curr + QStringLiteral("/index.theme");
                if (QFile::exists(idxPath)) {
                    QSettings settings(idxPath, QSettings::IniFormat);
                    settings.beginGroup(QStringLiteral("Icon Theme"));
                    const QString inh = settings.value(QStringLiteral("Inherits")).toString();
                    settings.endGroup();
                    for (const QString &part : inh.split(QLatin1Char(','), Qt::SkipEmptyParts)) {
                        const QString tr = part.trimmed();
                        if (!tr.isEmpty() && !visited.contains(tr) && !chain.contains(tr)) {
                            chain.append(tr);
                        }
                    }
                    break;
                }
            }
        }
        if (!visited.contains(QStringLiteral("hicolor"))) visited.insert(QStringLiteral("hicolor"));

        // 2. Scan icons from themes into quick lookup map
        QHash<QString, QString> iconMap; // icon_stem -> file_path
        for (const QString &theme : visited) {
            for (const QString &parentDir : themeBases) {
                const QString dirPath = parentDir + QLatin1Char('/') + theme;
                if (!QDir(dirPath).exists()) continue;

                QDirIterator it(dirPath, {QStringLiteral("*.svg"), QStringLiteral("*.png")}, QDir::Files, QDirIterator::Subdirectories);
                while (it.hasNext()) {
                    it.next();
                    const QString fileStem = it.fileInfo().baseName();
                    const QString filePath = it.filePath();
                    if (!iconMap.contains(fileStem)) {
                        iconMap.insert(fileStem, filePath);
                    }
                    const QString lowerStem = fileStem.toLower();
                    if (!iconMap.contains(lowerStem)) {
                        iconMap.insert(lowerStem, filePath);
                    }
                }
            }
        }

        // Add /usr/share/pixmaps
        QDirIterator pixIt(QStringLiteral("/usr/share/pixmaps"), {QStringLiteral("*.svg"), QStringLiteral("*.png")}, QDir::Files);
        while (pixIt.hasNext()) {
            pixIt.next();
            const QString fileStem = pixIt.fileInfo().baseName();
            if (!iconMap.contains(fileStem)) iconMap.insert(fileStem, pixIt.filePath());
            const QString lower = fileStem.toLower();
            if (!iconMap.contains(lower)) iconMap.insert(lower, pixIt.filePath());
        }

        // 3. Scan applications desktop files
        const QStringList appDirs = {
            QStringLiteral("/usr/share/applications"),
            QDir::homePath() + QStringLiteral("/.local/share/applications")
        };

        QJsonObject appCacheObj;
        for (const QString &appDir : appDirs) {
            if (!QDir(appDir).exists()) continue;
            const QFileInfoList entries = QDir(appDir).entryInfoList({QStringLiteral("*.desktop")}, QDir::Files);
            for (const QFileInfo &fi : entries) {
                const QString appId = fi.fileName();
                const QString appStem = fi.baseName().toLower();
                QString iconName;

                QFile df(fi.absoluteFilePath());
                if (df.open(QIODevice::ReadOnly | QIODevice::Text)) {
                    QTextStream in(&df);
                    while (!in.atEnd()) {
                        const QString line = in.readLine().trimmed();
                        if (line.startsWith(QLatin1String("Icon="))) {
                            iconName = line.mid(5).trimmed();
                            break;
                        }
                    }
                    df.close();
                }

                if (!iconName.isEmpty()) {
                    QString resolved;
                    if (QFileInfo(iconName).isAbsolute() && QFile::exists(iconName)) {
                        resolved = iconName;
                    } else if (iconMap.contains(iconName)) {
                        resolved = iconMap.value(iconName);
                    } else if (iconMap.contains(iconName.toLower())) {
                        resolved = iconMap.value(iconName.toLower());
                    }

                    if (!resolved.isEmpty()) {
                        const QString url = QStringLiteral("file://") + resolved;
                        appCacheObj.insert(appId, url);
                        appCacheObj.insert(appStem, url);
                    }
                }
            }
        }

        // 4. Save to ~/.config/quasar/app_icons.json atomically
        const QString quasarDir = QDir::homePath() + QStringLiteral("/.config/quasar");
        QDir().mkpath(quasarDir);
        const QString targetPath = quasarDir + QStringLiteral("/app_icons.json");

        QSaveFile saveFile(targetPath);
        if (saveFile.open(QIODevice::WriteOnly | QIODevice::Text)) {
            QJsonDocument doc(appCacheObj);
            saveFile.write(doc.toJson(QJsonDocument::Compact));
            saveFile.commit();
        }
    });
}

void IconThemeModel::setCursorShape(const QString &shape)
{
    if (shape.isEmpty() || shape == m_cursorShape) return;
    m_cursorShape = shape;
    emit customCursorChanged();
    auto *store = SettingsStore::instance();
    if (store) store->setValue(QStringLiteral("appearance.cursorShape"), shape);
    if (isCustomCursor()) {
        m_customCursorDebounceTimer.start(120);
    }
}

void IconThemeModel::setCursorFillColor(const QString &color)
{
    if (color.isEmpty() || color == m_cursorFillColor) return;
    m_cursorFillColor = color;
    emit customCursorChanged();
    auto *store = SettingsStore::instance();
    if (store) store->setValue(QStringLiteral("appearance.cursorFillColor"), color);
    if (isCustomCursor()) {
        m_customCursorDebounceTimer.start(120);
    }
}

void IconThemeModel::setCursorOutlineColor(const QString &color)
{
    if (color.isEmpty() || color == m_cursorOutlineColor) return;
    m_cursorOutlineColor = color;
    emit customCursorChanged();
    auto *store = SettingsStore::instance();
    if (store) store->setValue(QStringLiteral("appearance.cursorOutlineColor"), color);
    if (isCustomCursor()) {
        m_customCursorDebounceTimer.start(120);
    }
}

QImage IconThemeModel::renderCustomCursorImage(const QString &shape, const QString &fillHex, const QString &outlineHex, int size)
{
    const int w = qBound(16, size, 64);
    const int h = w;
    const qreal scale = w / 24.0;
    QImage img(w, h, QImage::Format_ARGB32_Premultiplied);
    img.fill(Qt::transparent);

    QColor fill(fillHex);
    if (!fill.isValid()) fill = Qt::white;

    QColor outline(outlineHex);
    if (!outline.isValid()) outline = Qt::black;

    const qreal outlineWidth = qMax(1.0, 1.6 * scale);

    QPainter p(&img);
    p.setRenderHint(QPainter::Antialiasing, true);
    p.setPen(QPen(outline, outlineWidth, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
    p.setBrush(QBrush(fill));

    if (shape == QLatin1String("classic")) {
        QPolygonF poly;
        poly << QPointF(0, 0)
             << QPointF(0, 18.0 * scale)
             << QPointF(4.0 * scale, 14.0 * scale)
             << QPointF(8.0 * scale, 22.0 * scale)
             << QPointF(11.0 * scale, 21.0 * scale)
             << QPointF(7.0 * scale, 13.0 * scale)
             << QPointF(13.0 * scale, 13.0 * scale);
        p.drawPolygon(poly);
    } else if (shape == QLatin1String("dot")) {
        const qreal r = qMax(2.0, 5.5 * scale);
        const qreal cx = w / 2.0;
        const qreal cy = h / 2.0;
        p.drawEllipse(QPointF(cx, cy), r, r);
    } else if (shape == QLatin1String("crosshair")) {
        const qreal cx = w / 2.0;
        const qreal cy = h / 2.0;
        const qreal arm = 8.0 * scale;
        const qreal gap = 2.0 * scale;

        // Outer stroke
        p.setPen(QPen(outline, outlineWidth + 1.2, Qt::SolidLine, Qt::RoundCap));
        p.drawLine(QPointF(cx - arm, cy), QPointF(cx - gap, cy));
        p.drawLine(QPointF(cx + gap, cy), QPointF(cx + arm, cy));
        p.drawLine(QPointF(cx, cy - arm), QPointF(cx, cy - gap));
        p.drawLine(QPointF(cx, cy + gap), QPointF(cx, cy + arm));

        // Inner fill
        p.setPen(QPen(fill, outlineWidth, Qt::SolidLine, Qt::RoundCap));
        p.drawLine(QPointF(cx - arm, cy), QPointF(cx - gap, cy));
        p.drawLine(QPointF(cx + gap, cy), QPointF(cx + arm, cy));
        p.drawLine(QPointF(cx, cy - arm), QPointF(cx, cy - gap));
        p.drawLine(QPointF(cx, cy + gap), QPointF(cx, cy + arm));

        // Center dot
        p.setPen(Qt::NoPen);
        p.setBrush(QBrush(fill));
        p.drawEllipse(QPointF(cx, cy), 1.5, 1.5);
    } else { // "modern"
        QPolygonF poly;
        poly << QPointF(1.0 * scale, 1.0 * scale)
             << QPointF(1.0 * scale, 19.0 * scale)
             << QPointF(5.0 * scale, 15.0 * scale)
             << QPointF(9.0 * scale, 22.0 * scale)
             << QPointF(12.0 * scale, 20.0 * scale)
             << QPointF(8.0 * scale, 14.0 * scale)
             << QPointF(14.0 * scale, 14.0 * scale);
        p.drawPolygon(poly);
    }

    p.end();
    return img;
}

bool IconThemeModel::generateCustomCursorFiles(const QString &shape, const QString &fillColor, const QString &outlineColor)
{
    if (!shape.isEmpty()) m_cursorShape = shape;
    if (!fillColor.isEmpty()) m_cursorFillColor = fillColor;
    if (!outlineColor.isEmpty()) m_cursorOutlineColor = outlineColor;
    doGenerateCustomCursorAsync();
    return true;
}

void IconThemeModel::doGenerateCustomCursorAsync()
{
    const QString shape = m_cursorShape.isEmpty() ? QStringLiteral("modern") : m_cursorShape;
    const QString fill = m_cursorFillColor.isEmpty() ? QStringLiteral("#FFFFFF") : m_cursorFillColor;
    const QString outline = m_cursorOutlineColor.isEmpty() ? QStringLiteral("#000000") : m_cursorOutlineColor;
    const int size = m_cursorSize;
    const QString customThemeDir = QDir::homePath() + QStringLiteral("/.icons/Quasar-Custom");
    const QString scriptPath = cursorThemeScriptPath();
    const QString previewPath = QDir::homePath() + QStringLiteral("/.cache/quasar/cursors/Quasar-Custom_%1.png").arg(QString::number(size));

    if (scriptPath.isEmpty()) {
        qWarning("generate_cursor_theme.py not found; custom cursor packaging is unavailable");
        return;
    }

    // Save instant in-memory preview PNG synchronously (<0.1ms)
    QImage previewImg = renderCustomCursorImage(shape, fill, outline, size);
    if (!previewImg.isNull()) {
        QDir().mkpath(QFileInfo(previewPath).absolutePath());
        previewImg.save(previewPath, "PNG");
    }

    // Run Xcursor packaging in background thread pool without freezing GUI
    QThreadPool::globalInstance()->start([this, shape, fill, outline, size, customThemeDir, scriptPath, previewPath]() {
        QProcess proc;
        proc.start(QStringLiteral("python3"), {
            scriptPath,
            customThemeDir,
            shape,
            fill,
            outline,
            previewPath,
            QString::number(size)
        });
        proc.waitForFinished(6000);
        if (proc.exitCode() == 0) {
            QMetaObject::invokeMethod(this, [this, size]() {
                if (m_currentCursorTheme == QStringLiteral("Quasar-Custom")) {
                    applyCursor(QStringLiteral("Quasar-Custom"), size);
                }
            }, Qt::QueuedConnection);
        }
    });
}

void IconThemeModel::applyCustomCursor()
{
    m_currentCursorTheme = QStringLiteral("Quasar-Custom");
    updateCurrentFlags();
    emit cursorThemeChanged();

    auto *store = SettingsStore::instance();
    if (store) {
        store->setValue(QStringLiteral("appearance.cursorTheme"), QStringLiteral("Quasar-Custom"));
    }

    m_customCursorDebounceTimer.start(0);
}

QString IconThemeModel::customCursorPreviewPath(const QString &shape, const QString &fillColor, const QString &outlineColor, int size)
{
    const int targetSize = qBound(16, size, 64);
    const QString cacheDir = QDir::homePath() + QStringLiteral("/.cache/quasar/cursors");
    QDir().mkpath(cacheDir);

    const QString key = QStringLiteral("%1_%2_%3_%4")
        .arg(shape, fillColor, outlineColor, QString::number(targetSize))
        .replace(QLatin1Char('#'), QStringLiteral(""));
    const QString previewPath = QStringLiteral("%1/preview_%2.png").arg(cacheDir, key);

    if (QFile::exists(previewPath) && QFileInfo(previewPath).size() > 0) {
        return QStringLiteral("file://") + previewPath;
    }

    // Native in-memory QPainter rendering (<0.1ms, no Python process)
    QImage img = renderCustomCursorImage(shape, fillColor, outlineColor, targetSize);
    if (!img.isNull()) {
        img.save(previewPath, "PNG");
        return QStringLiteral("file://") + previewPath;
    }

    return QString();
}

} // namespace gf

