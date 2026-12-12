#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QTimer>

namespace gf {

class SettingsStore;

/**
 * IconThemeModel: scans XDG icon and cursor themes across ~/.icons,
 * ~/.local/share/icons, and /usr/share/icons.
 *
 * Exposes icon and cursor theme lists, allows live switching via
 * hyprctl setcursor, ~/.icons/default/index.theme, GTK settings.ini,
 * and SettingsStore.
 */
class IconThemeModel : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(IconThemes)
    QML_SINGLETON

    Q_PROPERTY(QVariantList iconThemes READ iconThemes NOTIFY themesScanned)
    Q_PROPERTY(QVariantList cursorThemes READ cursorThemes NOTIFY themesScanned)

    Q_PROPERTY(QString currentIconTheme READ currentIconTheme WRITE setIconTheme NOTIFY iconThemeChanged)
    Q_PROPERTY(QString currentCursorTheme READ currentCursorTheme WRITE setCursorTheme NOTIFY cursorThemeChanged)
    Q_PROPERTY(QString iconTheme READ currentIconTheme WRITE setIconTheme NOTIFY iconThemeChanged)
    Q_PROPERTY(QString cursorTheme READ currentCursorTheme WRITE setCursorTheme NOTIFY cursorThemeChanged)

    Q_PROPERTY(int cursorSize READ cursorSize WRITE setCursorSize NOTIFY cursorSizeChanged)
    Q_PROPERTY(QList<int> availableCursorSizes READ availableCursorSizes CONSTANT)

    Q_PROPERTY(QString cursorShape READ cursorShape WRITE setCursorShape NOTIFY customCursorChanged)
    Q_PROPERTY(QString cursorFillColor READ cursorFillColor WRITE setCursorFillColor NOTIFY customCursorChanged)
    Q_PROPERTY(QString cursorOutlineColor READ cursorOutlineColor WRITE setCursorOutlineColor NOTIFY customCursorChanged)
    Q_PROPERTY(bool isCustomCursor READ isCustomCursor WRITE setIsCustomCursor NOTIFY cursorThemeChanged)
    Q_PROPERTY(QString presetCursorTheme READ presetCursorTheme WRITE setPresetCursorTheme NOTIFY presetCursorThemeChanged)

    // Spec aliases for QML / test compatibility
    Q_PROPERTY(QStringList installedIconThemes READ installedIconThemes NOTIFY themesScanned)
    Q_PROPERTY(QStringList installedCursorThemes READ installedCursorThemes NOTIFY themesScanned)
    Q_PROPERTY(bool isScanning READ isScanning NOTIFY scanningChanged)

public:
    explicit IconThemeModel(QObject *parent = nullptr);
    ~IconThemeModel() override = default;

    static IconThemeModel *instance();
    static IconThemeModel *create(QQmlEngine *, QJSEngine *);

    QVariantList iconThemes() const { return m_iconThemes; }
    QVariantList cursorThemes() const { return m_cursorThemes; }

    QString currentIconTheme() const { return m_currentIconTheme; }
    QString currentCursorTheme() const { return m_currentCursorTheme; }
    int cursorSize() const { return m_cursorSize; }
    QList<int> availableCursorSizes() const { return {16, 24, 32, 48}; }

    QString cursorShape() const { return m_cursorShape; }
    QString cursorFillColor() const { return m_cursorFillColor; }
    QString cursorOutlineColor() const { return m_cursorOutlineColor; }

    bool isCustomCursor() const { return m_currentCursorTheme == QStringLiteral("Quasar-Custom"); }
    Q_INVOKABLE void setIsCustomCursor(bool custom);
    QString presetCursorTheme() const { return m_presetCursorTheme; }
    Q_INVOKABLE void setPresetCursorTheme(const QString &theme);

    QStringList installedIconThemes() const;
    QStringList installedCursorThemes() const;
    bool isScanning() const { return m_isScanning; }

    Q_INVOKABLE void setIconTheme(const QString &theme);
    Q_INVOKABLE void setCursorTheme(const QString &theme);
    Q_INVOKABLE void setCursorSize(int size);
    Q_INVOKABLE void setCursor(const QString &theme, int size);

    Q_INVOKABLE void setCursorShape(const QString &shape);
    Q_INVOKABLE void setCursorFillColor(const QString &color);
    Q_INVOKABLE void setCursorOutlineColor(const QString &color);
    Q_INVOKABLE void applyCustomCursor();

    Q_INVOKABLE void scanThemes();
    Q_INVOKABLE void refresh() { scanThemes(); }
    Q_INVOKABLE static QString themeIconPath(const QString &themeName, const QString &iconName);
    Q_INVOKABLE QString resolveIcon(const QString &themeName, const QVariant &candidateNames) const;
    Q_INVOKABLE QString cursorPreviewPath(const QString &cursorTheme, int size);
    Q_INVOKABLE QString customCursorPreviewPath(const QString &shape, const QString &fillColor, const QString &outlineColor, int size);
    Q_INVOKABLE void regenerateAppIconCache();

signals:
    void iconThemeChanged();
    void cursorThemeChanged();
    void cursorSizeChanged();
    void customCursorChanged();
    void presetCursorThemeChanged();
    void themesScanned();
    void scanningChanged();
    void error(const QString &message);

private:
    struct ThemeInfo {
        QString id;
        QString name;
        QString comment;
        QString inherits;
        QString path;
        bool isCursor = false;
        bool isIcon = false;
    };

    void loadFromSettings();
    void applyCursor(const QString &theme, int size);
    void applyIconTheme(const QString &theme);
    void writeDefaultCursorThemeFile(const QString &theme);
    void writeGtkSettings(const QString &cursorTheme, int cursorSize, const QString &iconTheme);
    void syncGsettingsCursor(const QString &theme, int size);
    void syncGsettingsIcon(const QString &theme);
    void updateCurrentFlags();
    bool generateCustomCursorFiles(const QString &shape, const QString &fillColor, const QString &outlineColor);
    void doGenerateCustomCursorAsync();
    static QImage renderCustomCursorImage(const QString &shape, const QString &fillHex, const QString &outlineHex, int size);

    QVariantList m_iconThemes;
    QVariantList m_cursorThemes;

    QString m_currentIconTheme = QStringLiteral("Papirus-Dark");
    QString m_currentCursorTheme = QStringLiteral("Bibata-Modern-Classic");
    QString m_presetCursorTheme = QStringLiteral("Bibata-Modern-Classic");
    int m_cursorSize = 24;
    bool m_isScanning = false;

    QString m_cursorShape = QStringLiteral("modern");
    QString m_cursorFillColor = QStringLiteral("#FFFFFF");
    QString m_cursorOutlineColor = QStringLiteral("#000000");
    QTimer m_customCursorDebounceTimer;
};

} // namespace gf
