#pragma once

#include <QColor>
#include <QJsonObject>
#include <QObject>
#include <QProcess>
#include <QQmlEngine>
#include <QString>
#include <QVariantList>
#include <QVariantMap>
#include <QFileSystemWatcher>

namespace gf {

/**
 * ColorPaletteModel: Manages dynamic Material You colors extracted from wallpaper
 * via matugen, curated color swatches, and custom hex accents.
 */
class ColorPaletteModel : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(ColorPalette)
    QML_SINGLETON

    Q_PROPERTY(QString mode READ mode WRITE setMode NOTIFY modeChanged)
    Q_PROPERTY(QString contrast READ contrast WRITE setContrast NOTIFY contrastChanged)
    Q_PROPERTY(QString accentColor READ accentColor WRITE setAccentColor NOTIFY accentColorChanged)
    Q_PROPERTY(QString accentSource READ accentSource WRITE setAccentSource NOTIFY accentSourceChanged)
    Q_PROPERTY(QString wallpaperColor READ wallpaperColor NOTIFY wallpaperColorChanged)
    Q_PROPERTY(bool colorizeBorders READ colorizeBorders WRITE setColorizeBorders NOTIFY colorizeBordersChanged)
    Q_PROPERTY(bool colorizeShell READ colorizeShell WRITE setColorizeShell NOTIFY colorizeShellChanged)
    Q_PROPERTY(bool isGenerating READ isGenerating NOTIFY isGeneratingChanged)
    Q_PROPERTY(QVariantList curatedColors READ curatedColors CONSTANT)
    Q_PROPERTY(QVariantList curatedSwatches READ curatedColors CONSTANT)
    Q_PROPERTY(QVariantMap generatedPalette READ generatedPalette NOTIFY paletteGenerated)
    /// The palette the shell is actually wearing, read from the file matugen
    /// writes for it. Empty until one exists; callers fall back to their own
    /// colours, which is what they used before this existed.
    Q_PROPERTY(QVariantMap derivedPalette READ derivedPalette NOTIFY derivedPaletteChanged)

public:
    explicit ColorPaletteModel(QObject *parent = nullptr);
    ~ColorPaletteModel() override;

    static ColorPaletteModel *global();
    static ColorPaletteModel *create(QQmlEngine *, QJSEngine *);

    QString mode() const;
    void setMode(const QString &mode);

    QString contrast() const { return m_contrast; }
    void setContrast(const QString &contrast);

    QString accentColor() const { return m_accentColor; }
    void setAccentColor(const QString &hex);

    QString accentSource() const;
    void setAccentSource(const QString &source);

    QString wallpaperColor() const { return m_wallpaperColor; }

    bool colorizeBorders() const { return m_colorizeBorders; }
    void setColorizeBorders(bool enabled);

    bool colorizeShell() const { return m_colorizeShell; }
    void setColorizeShell(bool enabled);

    bool isGenerating() const { return m_isGenerating; }

    QVariantList curatedColors() const;
    QVariantMap generatedPalette() const { return m_generatedPalette; }

    Q_INVOKABLE void applyCuratedAccent(const QString &hexColor);
    Q_INVOKABLE void applyCustomAccent(const QString &hexColor);
    Q_INVOKABLE void applyAccent(const QString &hexColor);
    Q_INVOKABLE void generateFromWallpaper(const QString &wallpaperPath = QString(), const QString &contrast = QString());

    QVariantMap derivedPalette() const { return m_derivedPalette; }

    /// Where the generated palette is published. matugen's own template writes
    /// it, so it is the same colours the shell computed, not a second guess.
    static QString derivedPalettePath();

signals:
    void derivedPaletteChanged();
    void modeChanged();
    void contrastChanged();
    void accentColorChanged();
    void accentSourceChanged();
    void wallpaperColorChanged();
    void colorizeBordersChanged();
    void colorizeShellChanged();
    void isGeneratingChanged();
    void paletteGenerated();
    void error(const QString &message);

private slots:
    void onSettingsChanged(const QString &path);

private:
    void syncFromSettings();
    void loadDerivedPalette();
    /// The colour window borders should take: the palette the shell is wearing
    /// when the accent follows the wallpaper, otherwise the chosen accent.
    QString effectiveAccent() const;
    void runMatugenAsync(const QStringList &arguments, const QString &sourceType, const QString &targetHex = QString());
    void handleMatugenOutput(const QByteArray &output, const QString &sourceType, const QString &targetHex);
    static QString sanitizeHex(const QString &hex);
    QString currentSchemeMode() const;

    QVariantMap m_derivedPalette;
    QFileSystemWatcher m_derivedWatcher;

    QString m_mode = QStringLiteral("dynamic");     // "dynamic", "curated", "custom"
    QString m_contrast = QStringLiteral("standard");// "standard", "medium", "high"
    QString m_accentColor = QStringLiteral("#7CD9A2");
    QString m_accentSource = QStringLiteral("wallpaper"); // "wallpaper", "curated", "custom"
    QString m_wallpaperColor = QStringLiteral("#7CD9A2");
    bool m_colorizeBorders = true;
    bool m_colorizeShell = true;
    bool m_isGenerating = false;
    QVariantMap m_generatedPalette;

    QProcess *m_process = nullptr;
};

} // namespace gf
