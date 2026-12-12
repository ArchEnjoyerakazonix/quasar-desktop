#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QStringList>
#include <QTimer>

namespace gf {

class SettingsStore;

/**
 * FontConfigModel: manages interface & monospace font discovery, size,
 * hinting, antialiasing, and subpixel rendering geometry.
 *
 * Exposes singletons for QML (`FontConfig`) and C++ API.
 * Synchronizes with SettingsStore and writes ~/.config/fontconfig/fonts.conf
 * and gsettings without shell injection.
 */
class FontConfigModel : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(FontConfig)
    QML_SINGLETON

    Q_PROPERTY(QStringList interfaceFonts READ interfaceFonts NOTIFY fontsScanned)
    Q_PROPERTY(QStringList monospaceFonts READ monospaceFonts NOTIFY fontsScanned)
    Q_PROPERTY(QStringList allFonts READ allFonts NOTIFY fontsScanned)

    // Spec aliases for QML compatibility
    Q_PROPERTY(QStringList installedUiFonts READ interfaceFonts NOTIFY fontsScanned)
    Q_PROPERTY(QStringList installedMonoFonts READ monospaceFonts NOTIFY fontsScanned)

    Q_PROPERTY(QString currentInterfaceFont READ currentInterfaceFont WRITE setInterfaceFont NOTIFY interfaceFontChanged)
    Q_PROPERTY(QString currentMonospaceFont READ currentMonospaceFont WRITE setMonospaceFont NOTIFY monospaceFontChanged)
    Q_PROPERTY(QString interfaceFont READ currentInterfaceFont WRITE setInterfaceFont NOTIFY interfaceFontChanged)
    Q_PROPERTY(QString monospaceFont READ currentMonospaceFont WRITE setMonospaceFont NOTIFY monospaceFontChanged)

    Q_PROPERTY(int fontSize READ fontSize WRITE setFontSize NOTIFY fontSizeChanged)
    Q_PROPERTY(QString hinting READ hinting WRITE setHinting NOTIFY hintingChanged)
    Q_PROPERTY(bool antialiasing READ antialiasing WRITE setAntialiasing NOTIFY antialiasingChanged)
    Q_PROPERTY(QString subpixel READ subpixel WRITE setSubpixel NOTIFY subpixelChanged)
    Q_PROPERTY(bool isScanning READ isScanning NOTIFY scanningChanged)

public:
    explicit FontConfigModel(QObject *parent = nullptr);
    ~FontConfigModel() override = default;

    static FontConfigModel *instance();
    static FontConfigModel *create(QQmlEngine *, QJSEngine *);

    QStringList interfaceFonts() const { return m_interfaceFonts; }
    QStringList monospaceFonts() const { return m_monospaceFonts; }
    QStringList allFonts() const { return m_allFonts; }

    QString currentInterfaceFont() const { return m_interfaceFont; }
    QString currentMonospaceFont() const { return m_monospaceFont; }
    int fontSize() const { return m_fontSize; }
    QString hinting() const { return m_hinting; }
    bool antialiasing() const { return m_antialiasing; }
    QString subpixel() const { return m_subpixel; }
    bool isScanning() const { return m_isScanning; }

    Q_INVOKABLE void setInterfaceFont(const QString &font);
    Q_INVOKABLE void setMonospaceFont(const QString &font);
    Q_INVOKABLE void setFontSize(int size);
    Q_INVOKABLE void setHinting(const QString &hinting);
    Q_INVOKABLE void setAntialiasing(bool antialiasing);
    Q_INVOKABLE void setSubpixel(const QString &subpixel);

    Q_INVOKABLE void scanFonts();
    Q_INVOKABLE void refresh() { scanFonts(); }
    Q_INVOKABLE void applyFontSettings();
    Q_INVOKABLE static QString fontSampleText(const QString &family = QString());

signals:
    void interfaceFontChanged();
    void monospaceFontChanged();
    void fontSizeChanged();
    void hintingChanged();
    void antialiasingChanged();
    void subpixelChanged();
    void fontsScanned();
    void scanningChanged();
    void error(const QString &message);

private:
    void loadFromSettings();
    void writeFontConfigFile();
    void syncGsettings();
    static QString escapeXml(const QString &text);

    QStringList m_interfaceFonts;
    QStringList m_monospaceFonts;
    QStringList m_allFonts;

    QString m_interfaceFont;
    QString m_monospaceFont;
    int m_fontSize = 10;
    QString m_hinting = QStringLiteral("slight");
    bool m_antialiasing = true;
    QString m_subpixel = QStringLiteral("rgb");

    bool m_isScanning = false;
    QTimer m_debounceTimer;
};

} // namespace gf
