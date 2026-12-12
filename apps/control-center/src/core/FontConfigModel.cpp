#include "FontConfigModel.h"
#include "SettingsStore.h"

#include <QDir>
#include <QFile>
#include <QFontDatabase>
#include <QLoggingCategory>
#include <QProcess>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTextStream>

Q_LOGGING_CATEGORY(lcFontConfig, "quasar.fontconfig")

namespace gf {

namespace {

bool isMonospaceFont(const QString &family)
{
    if (QFontDatabase::isFixedPitch(family)) {
        return true;
    }

    const QString lower = family.toLower();
    return lower.contains(QLatin1String("mono"))
        || lower.contains(QLatin1String("code"))
        || lower.contains(QLatin1String("console"))
        || lower.contains(QLatin1String("terminal"))
        || lower.contains(QLatin1String("nerd font"))
        || lower.contains(QLatin1String("typewriter"))
        || lower.contains(QLatin1String("fixed"));
}

} // namespace

FontConfigModel *FontConfigModel::instance()
{
    static FontConfigModel model;
    return &model;
}

FontConfigModel *FontConfigModel::create(QQmlEngine *, QJSEngine *)
{
    return instance();
}

FontConfigModel::FontConfigModel(QObject *parent)
    : QObject(parent)
{
    m_debounceTimer.setSingleShot(true);
    m_debounceTimer.setInterval(100);
    connect(&m_debounceTimer, &QTimer::timeout, this, &FontConfigModel::applyFontSettings);

    loadFromSettings();
    scanFonts();

    // Listen for external settings changes
    auto *store = SettingsStore::instance();
    if (store) {
        connect(store, &SettingsStore::changed, this,
                [this](const QString &path, const QVariant &, const QVariant &newValue, SettingsStore::Origin origin) {
                    if (origin == SettingsStore::Origin::Ui) {
                        return; // already handled locally
                    }

                    if (path == QLatin1String("appearance.fontFamily") || path == QLatin1String("appearance.font.interface")) {
                        const QString font = newValue.toString();
                        if (!font.isEmpty() && font != m_interfaceFont) {
                            m_interfaceFont = font;
                            emit interfaceFontChanged();
                        }
                    } else if (path == QLatin1String("appearance.monospaceFont") || path == QLatin1String("appearance.font.monospace")) {
                        const QString font = newValue.toString();
                        if (!font.isEmpty() && font != m_monospaceFont) {
                            m_monospaceFont = font;
                            emit monospaceFontChanged();
                        }
                    } else if (path == QLatin1String("appearance.fontSize") || path == QLatin1String("appearance.font.sizePt")) {
                        const int sz = qBound(8, newValue.toInt(), 24);
                        if (sz != m_fontSize) {
                            m_fontSize = sz;
                            emit fontSizeChanged();
                        }
                    } else if (path == QLatin1String("appearance.fontHinting") || path == QLatin1String("appearance.font.hinting")) {
                        const QString h = newValue.toString();
                        if (!h.isEmpty() && h != m_hinting) {
                            m_hinting = h;
                            emit hintingChanged();
                        }
                    } else if (path == QLatin1String("appearance.fontAntialiasing")) {
                        const bool aa = newValue.toBool();
                        if (aa != m_antialiasing) {
                            m_antialiasing = aa;
                            emit antialiasingChanged();
                        }
                    } else if (path == QLatin1String("appearance.fontSubpixel")) {
                        const QString sp = newValue.toString();
                        if (!sp.isEmpty() && sp != m_subpixel) {
                            m_subpixel = sp;
                            emit subpixelChanged();
                        }
                    }
                });
    }
}

void FontConfigModel::loadFromSettings()
{
    auto *store = SettingsStore::instance();
    if (!store) {
        m_interfaceFont = QStringLiteral("Inter");
        m_monospaceFont = QStringLiteral("JetBrainsMono Nerd Font");
        m_fontSize = 10;
        m_hinting = QStringLiteral("slight");
        m_antialiasing = true;
        m_subpixel = QStringLiteral("rgb");
        return;
    }

    QVariant val = store->value(QStringLiteral("appearance.fontFamily"));
    if (!val.isValid() || val.toString().isEmpty()) {
        val = store->value(QStringLiteral("appearance.font.interface"));
    }
    m_interfaceFont = val.isValid() && !val.toString().isEmpty() ? val.toString() : QStringLiteral("Inter");

    val = store->value(QStringLiteral("appearance.monospaceFont"));
    if (!val.isValid() || val.toString().isEmpty()) {
        val = store->value(QStringLiteral("appearance.font.monospace"));
    }
    m_monospaceFont = val.isValid() && !val.toString().isEmpty() ? val.toString() : QStringLiteral("JetBrainsMono Nerd Font");

    val = store->value(QStringLiteral("appearance.fontSize"));
    if (!val.isValid()) {
        val = store->value(QStringLiteral("appearance.font.sizePt"));
    }
    m_fontSize = val.isValid() ? qBound(8, val.toInt(), 24) : 10;

    val = store->value(QStringLiteral("appearance.fontHinting"));
    if (!val.isValid() || val.toString().isEmpty()) {
        val = store->value(QStringLiteral("appearance.font.hinting"));
    }
    m_hinting = val.isValid() && !val.toString().isEmpty() ? val.toString() : QStringLiteral("slight");

    val = store->value(QStringLiteral("appearance.fontAntialiasing"));
    m_antialiasing = val.isValid() ? val.toBool() : true;

    val = store->value(QStringLiteral("appearance.fontSubpixel"));
    m_subpixel = val.isValid() && !val.toString().isEmpty() ? val.toString() : QStringLiteral("rgb");
}

void FontConfigModel::scanFonts()
{
    m_isScanning = true;
    emit scanningChanged();

    const QStringList families = QFontDatabase::families();
    QStringList interfaceList;
    QStringList monoList;
    QStringList allList;

    for (const QString &family : families) {
        if (family.isEmpty() || family.startsWith(QLatin1Char('.'))) {
            continue;
        }

        allList.append(family);
        if (isMonospaceFont(family)) {
            monoList.append(family);
        } else {
            interfaceList.append(family);
        }
    }

    // Sort case-insensitively
    auto compare = [](const QString &a, const QString &b) {
        return QString::compare(a, b, Qt::CaseInsensitive) < 0;
    };
    std::sort(interfaceList.begin(), interfaceList.end(), compare);
    std::sort(monoList.begin(), monoList.end(), compare);
    std::sort(allList.begin(), allList.end(), compare);

    interfaceList.removeDuplicates();
    monoList.removeDuplicates();
    allList.removeDuplicates();

    // Fallbacks if system font list is sparse
    if (interfaceList.isEmpty()) {
        interfaceList = {
            QStringLiteral("Inter"),
            QStringLiteral("Cantarell"),
            QStringLiteral("Roboto"),
            QStringLiteral("Noto Sans"),
            QStringLiteral("DejaVu Sans"),
            QStringLiteral("Liberation Sans"),
            QStringLiteral("Sans Serif")
        };
    }
    if (monoList.isEmpty()) {
        monoList = {
            QStringLiteral("JetBrainsMono Nerd Font"),
            QStringLiteral("FiraCode Nerd Font"),
            QStringLiteral("Hack"),
            QStringLiteral("Cascadia Code"),
            QStringLiteral("Source Code Pro"),
            QStringLiteral("DejaVu Sans Mono"),
            QStringLiteral("monospace")
        };
    }

    // Ensure currently selected fonts are present
    if (!m_interfaceFont.isEmpty() && !interfaceList.contains(m_interfaceFont)) {
        interfaceList.prepend(m_interfaceFont);
    }
    if (!m_monospaceFont.isEmpty() && !monoList.contains(m_monospaceFont)) {
        monoList.prepend(m_monospaceFont);
    }

    m_interfaceFonts = interfaceList;
    m_monospaceFonts = monoList;
    m_allFonts = allList;

    m_isScanning = false;
    emit scanningChanged();
    emit fontsScanned();
}

void FontConfigModel::setInterfaceFont(const QString &font)
{
    if (font.isEmpty() || font == m_interfaceFont) {
        return;
    }

    m_interfaceFont = font;
    emit interfaceFontChanged();

    auto *store = SettingsStore::instance();
    if (store) {
        store->setValue(QStringLiteral("appearance.fontFamily"), font);
        store->setValue(QStringLiteral("appearance.font.interface"), font);
    }

    m_debounceTimer.start();
}

void FontConfigModel::setMonospaceFont(const QString &font)
{
    if (font.isEmpty() || font == m_monospaceFont) {
        return;
    }

    m_monospaceFont = font;
    emit monospaceFontChanged();

    auto *store = SettingsStore::instance();
    if (store) {
        store->setValue(QStringLiteral("appearance.monospaceFont"), font);
        store->setValue(QStringLiteral("appearance.font.monospace"), font);
    }

    m_debounceTimer.start();
}

void FontConfigModel::setFontSize(int size)
{
    const int clamped = qBound(8, size, 24);
    if (clamped == m_fontSize) {
        return;
    }

    m_fontSize = clamped;
    emit fontSizeChanged();

    auto *store = SettingsStore::instance();
    if (store) {
        store->setValue(QStringLiteral("appearance.fontSize"), clamped);
        store->setValue(QStringLiteral("appearance.font.sizePt"), clamped);
    }

    m_debounceTimer.start();
}

void FontConfigModel::setHinting(const QString &hinting)
{
    QString validHinting = hinting.toLower().trimmed();
    if (validHinting != QLatin1String("none") && validHinting != QLatin1String("slight")
        && validHinting != QLatin1String("medium") && validHinting != QLatin1String("full")) {
        validHinting = QStringLiteral("slight");
    }

    if (validHinting == m_hinting) {
        return;
    }

    m_hinting = validHinting;
    emit hintingChanged();

    auto *store = SettingsStore::instance();
    if (store) {
        store->setValue(QStringLiteral("appearance.fontHinting"), validHinting);
        store->setValue(QStringLiteral("appearance.font.hinting"), validHinting);
    }

    m_debounceTimer.start();
}

void FontConfigModel::setAntialiasing(bool antialiasing)
{
    if (antialiasing == m_antialiasing) {
        return;
    }

    m_antialiasing = antialiasing;
    emit antialiasingChanged();

    auto *store = SettingsStore::instance();
    if (store) {
        store->setValue(QStringLiteral("appearance.fontAntialiasing"), antialiasing);
    }

    m_debounceTimer.start();
}

void FontConfigModel::setSubpixel(const QString &subpixel)
{
    QString validSubpixel = subpixel.toLower().trimmed();
    if (validSubpixel != QLatin1String("rgb") && validSubpixel != QLatin1String("bgr")
        && validSubpixel != QLatin1String("none")) {
        validSubpixel = QStringLiteral("rgb");
    }

    if (validSubpixel == m_subpixel) {
        return;
    }

    m_subpixel = validSubpixel;
    emit subpixelChanged();

    auto *store = SettingsStore::instance();
    if (store) {
        store->setValue(QStringLiteral("appearance.fontSubpixel"), validSubpixel);
    }

    m_debounceTimer.start();
}

void FontConfigModel::applyFontSettings()
{
    writeFontConfigFile();
    syncGsettings();
}

QString FontConfigModel::escapeXml(const QString &text)
{
    QString result = text;
    result.replace(QLatin1Char('&'), QStringLiteral("&amp;"));
    result.replace(QLatin1Char('<'), QStringLiteral("&lt;"));
    result.replace(QLatin1Char('>'), QStringLiteral("&gt;"));
    result.replace(QLatin1Char('"'), QStringLiteral("&quot;"));
    result.replace(QLatin1Char('\''), QStringLiteral("&apos;"));
    return result;
}

void FontConfigModel::writeFontConfigFile()
{
    const QString configDir = QDir::homePath() + QStringLiteral("/.config/fontconfig");
    QDir().mkpath(configDir);

    const QString targetFile = configDir + QStringLiteral("/fonts.conf");
    QSaveFile file(targetFile);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text)) {
        qCWarning(lcFontConfig) << "Could not open fonts.conf for writing:" << file.errorString();
        emit error(QStringLiteral("Failed to write font configuration file: ") + file.errorString());
        return;
    }

    const QString hintStyle = m_hinting == QLatin1String("none") ? QStringLiteral("hintnone")
                            : m_hinting == QLatin1String("medium") ? QStringLiteral("hintmedium")
                            : m_hinting == QLatin1String("full") ? QStringLiteral("hintfull")
                            : QStringLiteral("hintslight");

    const QString rgbaStyle = m_subpixel == QLatin1String("bgr") ? QStringLiteral("bgr")
                            : m_subpixel == QLatin1String("none") ? QStringLiteral("none")
                            : QStringLiteral("rgb");

    QTextStream out(&file);
    out << "<?xml version=\"1.0\"?>\n";
    out << "<!DOCTYPE fontconfig SYSTEM \"urn:fontconfig:fonts.dtd\">\n";
    out << "<!-- Generated by Quasar Control Center -->\n";
    out << "<fontconfig>\n";
    out << "  <match target=\"font\">\n";
    out << "    <edit name=\"antialias\" mode=\"assign\">\n";
    out << "      <bool>" << (m_antialiasing ? "true" : "false") << "</bool>\n";
    out << "    </edit>\n";
    out << "    <edit name=\"hinting\" mode=\"assign\">\n";
    out << "      <bool>" << (m_hinting != QLatin1String("none") ? "true" : "false") << "</bool>\n";
    out << "    </edit>\n";
    out << "    <edit name=\"hintstyle\" mode=\"assign\">\n";
    out << "      <const>" << hintStyle << "</const>\n";
    out << "    </edit>\n";
    out << "    <edit name=\"rgba\" mode=\"assign\">\n";
    out << "      <const>" << rgbaStyle << "</const>\n";
    out << "    </edit>\n";
    out << "    <edit name=\"lcdfilter\" mode=\"assign\">\n";
    out << "      <const>lcddefault</const>\n";
    out << "    </edit>\n";
    out << "  </match>\n";
    out << "  <alias>\n";
    out << "    <family>sans-serif</family>\n";
    out << "    <prefer>\n";
    out << "      <family>" << escapeXml(m_interfaceFont) << "</family>\n";
    out << "      <family>Noto Sans</family>\n";
    out << "      <family>DejaVu Sans</family>\n";
    out << "    </prefer>\n";
    out << "  </alias>\n";
    out << "  <alias>\n";
    out << "    <family>monospace</family>\n";
    out << "    <prefer>\n";
    out << "      <family>" << escapeXml(m_monospaceFont) << "</family>\n";
    out << "      <family>monospace</family>\n";
    out << "    </prefer>\n";
    out << "  </alias>\n";
    out << "</fontconfig>\n";

    if (!file.commit()) {
        qCWarning(lcFontConfig) << "Failed to commit fonts.conf:" << file.errorString();
    }
}

void FontConfigModel::syncGsettings()
{
    const QString gsettings = QStandardPaths::findExecutable(QStringLiteral("gsettings"));
    if (gsettings.isEmpty()) {
        return;
    }

    const QString fontVal = QStringLiteral("%1 %2").arg(m_interfaceFont).arg(m_fontSize);
    const QString monoVal = QStringLiteral("%1 %2").arg(m_monospaceFont).arg(m_fontSize);
    const QString antialiasVal = !m_antialiasing ? QStringLiteral("none")
                               : m_subpixel == QLatin1String("none") ? QStringLiteral("grayscale")
                               : QStringLiteral("rgba");

    QProcess::startDetached(gsettings, {
        QStringLiteral("set"),
        QStringLiteral("org.gnome.desktop.interface"),
        QStringLiteral("font-name"),
        fontVal
    });

    QProcess::startDetached(gsettings, {
        QStringLiteral("set"),
        QStringLiteral("org.gnome.desktop.interface"),
        QStringLiteral("monospace-font-name"),
        monoVal
    });

    QProcess::startDetached(gsettings, {
        QStringLiteral("set"),
        QStringLiteral("org.gnome.desktop.interface"),
        QStringLiteral("font-antialiasing"),
        antialiasVal
    });

    QProcess::startDetached(gsettings, {
        QStringLiteral("set"),
        QStringLiteral("org.gnome.desktop.interface"),
        QStringLiteral("font-hinting"),
        m_hinting
    });
}

QString FontConfigModel::fontSampleText(const QString &family)
{
    Q_UNUSED(family);
    return QStringLiteral("The quick brown fox jumps over the lazy dog. 1234567890 · $ € £ ¥");
}

} // namespace gf
