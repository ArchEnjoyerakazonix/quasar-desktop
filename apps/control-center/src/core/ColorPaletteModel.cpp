#include "ColorPaletteModel.h"
#include <QDebug>
#include <QFile>

#include "HyprlandEffectsModel.h"
#include "SettingsController.h"
#include "SettingsStore.h"

#include <QDir>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLoggingCategory>
#include <QRegularExpression>
#include <QStandardPaths>

namespace gf {

Q_LOGGING_CATEGORY(lcColors, "quasar.colors")

ColorPaletteModel::ColorPaletteModel(QObject *parent)
    : QObject(parent)
{
    syncFromSettings();
    loadDerivedPalette();

    // The file appears and is rewritten whenever the wallpaper changes, so the
    // directory is watched as well: a watcher on a path that is replaced by
    // rename stops firing after the first write.
    const QString path = derivedPalettePath();
    m_derivedWatcher.addPath(QFileInfo(path).absolutePath());
    if (QFile::exists(path))
        m_derivedWatcher.addPath(path);
    connect(&m_derivedWatcher, &QFileSystemWatcher::fileChanged, this, [this] { loadDerivedPalette(); });
    connect(&m_derivedWatcher, &QFileSystemWatcher::directoryChanged, this, [this] {
        const QString p = derivedPalettePath();
        if (QFile::exists(p) && !m_derivedWatcher.files().contains(p))
            m_derivedWatcher.addPath(p);
        loadDerivedPalette();
    });

    auto *store = SettingsStore::instance();
    connect(store, &SettingsStore::changed, this,
            [this](const QString &path, const QVariant &, const QVariant &, SettingsStore::Origin) {
                onSettingsChanged(path);
            });
}

QString ColorPaletteModel::derivedPalettePath()
{
    // GenericCacheLocation is ~/.cache itself; CacheLocation appends the
    // application's own name, which is not where the shell publishes.
    return QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation)
           + QStringLiteral("/quickshell-colors.json");
}

QString ColorPaletteModel::effectiveAccent() const
{
    if (m_accentSource == QLatin1String("wallpaper")) {
        const QString primary = m_derivedPalette.value(QStringLiteral("primary")).toString();
        if (!primary.isEmpty())
            return primary;
    }
    return m_accentColor;
}

void ColorPaletteModel::loadDerivedPalette()
{
    QFile file(derivedPalettePath());
    if (!file.open(QIODevice::ReadOnly))
        return;

    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll());
    if (!doc.isObject())
        return;

    const QVariantMap next = doc.object().toVariantMap();
    if (next == m_derivedPalette || next.isEmpty())
        return;

    m_derivedPalette = next;
    emit derivedPaletteChanged();

    // Borders follow the wallpaper too, or they are the one thing on screen
    // still wearing the colour that was chosen three wallpapers ago.
    if (m_colorizeBorders && m_accentSource == QLatin1String("wallpaper")) {
        SettingsController::global()->setValue(
            QStringLiteral("windowManager.borderColorActive"), effectiveAccent());
    }
}

ColorPaletteModel::~ColorPaletteModel()
{
    if (m_process) {
        if (m_process->state() != QProcess::NotRunning) {
            m_process->kill();
            m_process->waitForFinished(500);
        }
        delete m_process;
        m_process = nullptr;
    }
}

ColorPaletteModel *ColorPaletteModel::global()
{
    static ColorPaletteModel instance;
    return &instance;
}

ColorPaletteModel *ColorPaletteModel::create(QQmlEngine *, QJSEngine *)
{
    auto *manager = global();
    QQmlEngine::setObjectOwnership(manager, QQmlEngine::CppOwnership);
    return manager;
}

QVariantList ColorPaletteModel::curatedColors() const
{
    return {
        QVariantMap{{QStringLiteral("name"), QStringLiteral("Emerald")}, {QStringLiteral("color"), QStringLiteral("#7CD9A2")}},
        QVariantMap{{QStringLiteral("name"), QStringLiteral("Sapphire")}, {QStringLiteral("color"), QStringLiteral("#7AA2F7")}},
        QVariantMap{{QStringLiteral("name"), QStringLiteral("Violet")}, {QStringLiteral("color"), QStringLiteral("#BB9AF7")}},
        QVariantMap{{QStringLiteral("name"), QStringLiteral("Rose")}, {QStringLiteral("color"), QStringLiteral("#F7768E")}},
        QVariantMap{{QStringLiteral("name"), QStringLiteral("Amber")}, {QStringLiteral("color"), QStringLiteral("#E0AF68")}},
        QVariantMap{{QStringLiteral("name"), QStringLiteral("Sunset")}, {QStringLiteral("color"), QStringLiteral("#FF9E64")}},
        QVariantMap{{QStringLiteral("name"), QStringLiteral("Crimson")}, {QStringLiteral("color"), QStringLiteral("#F75555")}},
        QVariantMap{{QStringLiteral("name"), QStringLiteral("Cyan")}, {QStringLiteral("color"), QStringLiteral("#7DCFFF")}}
    };
}

QString ColorPaletteModel::mode() const
{
    if (m_accentSource == QLatin1String("wallpaper"))
        return QStringLiteral("dynamic");
    if (m_accentSource == QLatin1String("curated"))
        return QStringLiteral("curated");
    if (m_accentSource == QLatin1String("custom"))
        return QStringLiteral("custom");
    return m_mode;
}

void ColorPaletteModel::setMode(const QString &mode)
{
    const QString lower = mode.toLower();
    if (lower == QLatin1String("dynamic") || lower == QLatin1String("wallpaper")) {
        m_mode = QStringLiteral("dynamic");
        setAccentSource(QStringLiteral("wallpaper"));
        const QString wallpaper = SettingsStore::instance()->value(QStringLiteral("desktop.wallpaper.path")).toString();
        if (!wallpaper.isEmpty()) {
            generateFromWallpaper(wallpaper, m_contrast);
        }
    } else if (lower == QLatin1String("curated")) {
        m_mode = QStringLiteral("curated");
        setAccentSource(QStringLiteral("curated"));
    } else if (lower == QLatin1String("custom")) {
        m_mode = QStringLiteral("custom");
        setAccentSource(QStringLiteral("custom"));
    } else {
        m_mode = mode;
        emit modeChanged();
    }
}

void ColorPaletteModel::setContrast(const QString &contrast)
{
    if (m_contrast == contrast)
        return;
    m_contrast = contrast;
    emit contrastChanged();

    SettingsController::global()->setValue(QStringLiteral("appearance.contrast"), m_contrast);

    if (m_mode == QLatin1String("dynamic") || m_accentSource == QLatin1String("wallpaper")) {
        const QString wallpaper = SettingsStore::instance()->value(QStringLiteral("desktop.wallpaper.path")).toString();
        if (!wallpaper.isEmpty())
            generateFromWallpaper(wallpaper, m_contrast);
    } else {
        applyAccent(m_accentColor);
    }
}

void ColorPaletteModel::setAccentColor(const QString &hex)
{
    const QString sanitized = sanitizeHex(hex);
    if (sanitized.isEmpty() || sanitized == m_accentColor)
        return;

    m_accentColor = sanitized;
    emit accentColorChanged();

    auto *controller = SettingsController::global();
    controller->setValue(QStringLiteral("appearance.accentColor"), m_accentColor);
    if (m_colorizeBorders) {
        controller->setValue(QStringLiteral("windowManager.borderColorActive"), effectiveAccent());
    }
}

QString ColorPaletteModel::accentSource() const
{
    return m_accentSource;
}

void ColorPaletteModel::setAccentSource(const QString &source)
{
    if (m_accentSource == source)
        return;
    m_accentSource = source;
    emit accentSourceChanged();
    emit modeChanged();

    SettingsController::global()->setValue(QStringLiteral("appearance.accentSource"), m_accentSource);
}

void ColorPaletteModel::setColorizeBorders(bool enabled)
{
    if (m_colorizeBorders == enabled)
        return;
    m_colorizeBorders = enabled;
    emit colorizeBordersChanged();

    SettingsController::global()->setValue(QStringLiteral("appearance.colorizeBorders"), m_colorizeBorders);
    if (m_colorizeBorders) {
        SettingsController::global()->setValue(QStringLiteral("windowManager.borderColorActive"), effectiveAccent());
    }
}

void ColorPaletteModel::setColorizeShell(bool enabled)
{
    if (m_colorizeShell == enabled)
        return;
    m_colorizeShell = enabled;
    emit colorizeShellChanged();

    SettingsController::global()->setValue(QStringLiteral("appearance.colorizeShell"), m_colorizeShell);
}

void ColorPaletteModel::applyCuratedAccent(const QString &hexColor)
{
    const QString sanitized = sanitizeHex(hexColor);
    if (sanitized.isEmpty())
        return;

    m_mode = QStringLiteral("curated");
    setAccentSource(QStringLiteral("curated"));
    setAccentColor(sanitized);
    HyprlandEffectsModel::global()->sendBorderColor(sanitized);

    // Run matugen in background for full token generation
    QStringList args{
        QStringLiteral("color"),
        QStringLiteral("hex"),
        sanitized,
        QStringLiteral("--dry-run"),
        QStringLiteral("-j"),
        QStringLiteral("hex"),
        QStringLiteral("-m"),
        currentSchemeMode()
    };
    if (m_contrast == QLatin1String("medium")) {
        args << QStringLiteral("--contrast") << QStringLiteral("0.5");
    } else if (m_contrast == QLatin1String("high")) {
        args << QStringLiteral("--contrast") << QStringLiteral("1.0");
    }

    runMatugenAsync(args, QStringLiteral("hex"), sanitized);
}

void ColorPaletteModel::applyCustomAccent(const QString &hexColor)
{
    const QString sanitized = sanitizeHex(hexColor);
    if (sanitized.isEmpty())
        return;

    m_mode = QStringLiteral("custom");
    setAccentSource(QStringLiteral("custom"));
    setAccentColor(sanitized);
    HyprlandEffectsModel::global()->sendBorderColor(sanitized);

    QStringList args{
        QStringLiteral("color"),
        QStringLiteral("hex"),
        sanitized,
        QStringLiteral("--dry-run"),
        QStringLiteral("-j"),
        QStringLiteral("hex"),
        QStringLiteral("-m"),
        currentSchemeMode()
    };
    if (m_contrast == QLatin1String("medium")) {
        args << QStringLiteral("--contrast") << QStringLiteral("0.5");
    } else if (m_contrast == QLatin1String("high")) {
        args << QStringLiteral("--contrast") << QStringLiteral("1.0");
    }

    runMatugenAsync(args, QStringLiteral("hex"), sanitized);
}

void ColorPaletteModel::applyAccent(const QString &hexColor)
{
    const QString sanitized = sanitizeHex(hexColor);
    if (sanitized.isEmpty())
        return;

    setAccentColor(sanitized);

    QStringList args{
        QStringLiteral("color"),
        QStringLiteral("hex"),
        sanitized,
        QStringLiteral("--dry-run"),
        QStringLiteral("-j"),
        QStringLiteral("hex"),
        QStringLiteral("-m"),
        currentSchemeMode()
    };
    if (m_contrast == QLatin1String("medium")) {
        args << QStringLiteral("--contrast") << QStringLiteral("0.5");
    } else if (m_contrast == QLatin1String("high")) {
        args << QStringLiteral("--contrast") << QStringLiteral("1.0");
    }

    runMatugenAsync(args, QStringLiteral("hex"), sanitized);
}

void ColorPaletteModel::generateFromWallpaper(const QString &wallpaperPath, const QString &contrast)
{
    QString path = wallpaperPath;
    if (path.isEmpty()) {
        path = SettingsStore::instance()->value(QStringLiteral("desktop.wallpaper.path")).toString();
    }
    if (path.startsWith(QLatin1String("file://"))) {
        path = QUrl(path).toLocalFile();
    }

    if (path.isEmpty() || !QFileInfo::exists(path)) {
        qCDebug(lcColors) << "wallpaper file does not exist for matugen extraction:" << path;
        return;
    }

    const QString effContrast = contrast.isEmpty() ? m_contrast : contrast;

    QStringList args{
        QStringLiteral("image"),
        path,
        QStringLiteral("--dry-run"),
        QStringLiteral("-j"),
        QStringLiteral("hex"),
        QStringLiteral("-m"),
        currentSchemeMode(),
        QStringLiteral("--source-color-index"),
        QStringLiteral("0")
    };
    if (effContrast == QLatin1String("medium")) {
        args << QStringLiteral("--contrast") << QStringLiteral("0.5");
    } else if (effContrast == QLatin1String("high")) {
        args << QStringLiteral("--contrast") << QStringLiteral("1.0");
    }

    runMatugenAsync(args, QStringLiteral("wallpaper"), QString());
}

void ColorPaletteModel::runMatugenAsync(const QStringList &arguments, const QString &sourceType, const QString &targetHex)
{
    const QString matugenBin = QStandardPaths::findExecutable(QStringLiteral("matugen"));
    if (matugenBin.isEmpty()) {
        qCWarning(lcColors) << "matugen binary not found in PATH; skipping palette generation";
        if (m_isGenerating) {
            m_isGenerating = false;
            emit isGeneratingChanged();
        }
        return;
    }

    if (m_process) {
        if (m_process->state() != QProcess::NotRunning) {
            m_process->kill();
            m_process->waitForFinished(200);
        }
        m_process->deleteLater();
        m_process = nullptr;
    }

    m_isGenerating = true;
    emit isGeneratingChanged();

    m_process = new QProcess(this);
    connect(m_process, &QProcess::finished, this, [this, sourceType, targetHex](int exitCode, QProcess::ExitStatus exitStatus) {
        m_isGenerating = false;
        emit isGeneratingChanged();

        if (exitStatus == QProcess::NormalExit && exitCode == 0) {
            const QByteArray output = m_process->readAllStandardOutput();
            handleMatugenOutput(output, sourceType, targetHex);
        } else {
            const QString err = QString::fromUtf8(m_process->readAllStandardError()).trimmed();
            qCWarning(lcColors) << "matugen process failed:" << exitCode << err;
            emit error(tr("Failed to generate palette: %1").arg(err));
        }

        m_process->deleteLater();
        m_process = nullptr;
    });

    connect(m_process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError procErr) {
        m_isGenerating = false;
        emit isGeneratingChanged();
        qCWarning(lcColors) << "matugen process error occurred:" << procErr;
    });

    qCDebug(lcColors) << "starting matugen async:" << matugenBin << arguments;
    m_process->start(matugenBin, arguments);
}

void ColorPaletteModel::handleMatugenOutput(const QByteArray &output, const QString &sourceType, const QString &targetHex)
{
    QJsonParseError parseError{};
    const QJsonDocument doc = QJsonDocument::fromJson(output, &parseError);
    if (doc.isNull() || !doc.isObject()) {
        qCWarning(lcColors) << "invalid JSON from matugen:" << parseError.errorString();
        return;
    }

    const QJsonObject root = doc.object();
    const QJsonObject colors = root.value(QStringLiteral("colors")).toObject();
    if (colors.isEmpty()) {
        qCWarning(lcColors) << "matugen JSON did not contain 'colors' object";
        return;
    }

    m_generatedPalette.clear();
    const QString modeKey = currentSchemeMode();

    for (auto it = colors.begin(); it != colors.end(); ++it) {
        const QString token = it.key();
        if (it.value().isObject()) {
            const QJsonObject colorObj = it.value().toObject();
            if (colorObj.contains(modeKey) && colorObj.value(modeKey).isObject()) {
                m_generatedPalette.insert(token, colorObj.value(modeKey).toObject().value(QStringLiteral("color")).toString());
            } else if (colorObj.contains(QStringLiteral("default")) && colorObj.value(QStringLiteral("default")).isObject()) {
                m_generatedPalette.insert(token, colorObj.value(QStringLiteral("default")).toObject().value(QStringLiteral("color")).toString());
            } else if (colorObj.contains(QStringLiteral("color"))) {
                m_generatedPalette.insert(token, colorObj.value(QStringLiteral("color")).toString());
            }
        }
    }

    QString extractedPrimary;
    if (m_generatedPalette.contains(QStringLiteral("primary"))) {
        extractedPrimary = m_generatedPalette.value(QStringLiteral("primary")).toString();
    }

    if (sourceType == QLatin1String("wallpaper")) {
        if (!extractedPrimary.isEmpty()) {
            m_wallpaperColor = extractedPrimary;
            emit wallpaperColorChanged();

            if (m_accentSource == QLatin1String("wallpaper") || m_mode == QLatin1String("dynamic")) {
                m_accentColor = extractedPrimary;
                emit accentColorChanged();
                SettingsController::global()->setValue(QStringLiteral("appearance.accentColor"), m_accentColor);
                if (m_colorizeBorders) {
                    SettingsController::global()->setValue(QStringLiteral("windowManager.borderColorActive"), effectiveAccent());
                }
            }
        }
    } else if (sourceType == QLatin1String("hex")) {
        if (!targetHex.isEmpty()) {
            m_accentColor = targetHex;
            emit accentColorChanged();
        }
    }

    emit paletteGenerated();
    qCInfo(lcColors) << "generated palette with" << m_generatedPalette.size() << "tokens; accent:" << m_accentColor;
}

void ColorPaletteModel::onSettingsChanged(const QString &path)
{
    auto *store = SettingsStore::instance();
    if (path == QLatin1String("appearance.accentColor")) {
        const QString val = store->value(path).toString();
        if (val != m_accentColor) {
            m_accentColor = val;
            emit accentColorChanged();
        }
    } else if (path == QLatin1String("appearance.accentSource")) {
        const QString val = store->value(path).toString();
        if (val != m_accentSource) {
            m_accentSource = val;
            emit accentSourceChanged();
            emit modeChanged();
        }
    } else if (path == QLatin1String("appearance.contrast")) {
        const QString val = store->value(path).toString();
        if (!val.isEmpty() && val != m_contrast) {
            m_contrast = val;
            emit contrastChanged();
        }
    } else if (path == QLatin1String("appearance.colorizeBorders")) {
        const bool val = store->value(path).toBool();
        if (val != m_colorizeBorders) {
            m_colorizeBorders = val;
            emit colorizeBordersChanged();
        }
    } else if (path == QLatin1String("appearance.colorizeShell")) {
        const bool val = store->value(path).toBool();
        if (val != m_colorizeShell) {
            m_colorizeShell = val;
            emit colorizeShellChanged();
        }
    } else if (path == QLatin1String("desktop.wallpaper.path")) {
        if (m_accentSource == QLatin1String("wallpaper") || m_mode == QLatin1String("dynamic")) {
            const QString newWall = store->value(path).toString();
            if (!newWall.isEmpty()) {
                generateFromWallpaper(newWall, m_contrast);
            }
        }
    } else if (path == QLatin1String("appearance.colorScheme")) {
        if (m_accentSource == QLatin1String("wallpaper") || m_mode == QLatin1String("dynamic")) {
            const QString wall = store->value(QStringLiteral("desktop.wallpaper.path")).toString();
            if (!wall.isEmpty())
                generateFromWallpaper(wall, m_contrast);
        } else {
            applyAccent(m_accentColor);
        }
    }
}

void ColorPaletteModel::syncFromSettings()
{
    auto *store = SettingsStore::instance();
    const QVariant accentVal = store->value(QStringLiteral("appearance.accentColor"));
    m_accentColor = (accentVal.isValid() && !accentVal.toString().isEmpty()) ? accentVal.toString() : QStringLiteral("#7CD9A2");

    const QVariant sourceVal = store->value(QStringLiteral("appearance.accentSource"));
    m_accentSource = (sourceVal.isValid() && !sourceVal.toString().isEmpty()) ? sourceVal.toString() : QStringLiteral("wallpaper");

    const QVariant contrastVal = store->value(QStringLiteral("appearance.contrast"));
    m_contrast = (contrastVal.isValid() && !contrastVal.toString().isEmpty()) ? contrastVal.toString() : QStringLiteral("standard");

    const QVariant bordersVal = store->value(QStringLiteral("appearance.colorizeBorders"));
    m_colorizeBorders = bordersVal.isValid() ? bordersVal.toBool() : true;

    const QVariant shellVal = store->value(QStringLiteral("appearance.colorizeShell"));
    m_colorizeShell = shellVal.isValid() ? shellVal.toBool() : true;

    if (m_accentSource == QLatin1String("wallpaper"))
        m_mode = QStringLiteral("dynamic");
    else if (m_accentSource == QLatin1String("curated"))
        m_mode = QStringLiteral("curated");
    else if (m_accentSource == QLatin1String("custom"))
        m_mode = QStringLiteral("custom");
    else
        m_mode = QStringLiteral("dynamic");
}

QString ColorPaletteModel::sanitizeHex(const QString &hex)
{
    QString trimmed = hex.trimmed();
    if (!trimmed.startsWith(QLatin1Char('#')))
        trimmed.prepend(QLatin1Char('#'));

    static const QRegularExpression hexRegex(QStringLiteral("^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$"));
    if (hexRegex.match(trimmed).hasMatch()) {
        return trimmed.left(7).toUpper();
    }
    return QString();
}

QString ColorPaletteModel::currentSchemeMode() const
{
    const QString scheme = SettingsStore::instance()->value(QStringLiteral("appearance.colorScheme")).toString();
    return (scheme == QLatin1String("light")) ? QStringLiteral("light") : QStringLiteral("dark");
}

} // namespace gf
