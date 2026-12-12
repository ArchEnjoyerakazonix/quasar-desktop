#pragma once

#include <QAbstractListModel>
#include <QFileSystemWatcher>
#include <QJsonObject>
#include <QQmlEngine>
#include <QString>

namespace gf {

class DBusNotifier;

/**
 * Themes: named bundles of appearance settings.
 *
 * A theme is *not* a parallel styling system. It is a patch of ordinary
 * settings keys, which means:
 *   - applying one is a single undoable transaction (one snackbar, one write);
 *   - a theme can never set a key that does not exist in the schema;
 *   - hand-tuning a value afterwards is not "fighting the theme", it is just
 *     another settings change.
 *
 * File shape (~/.config/quasar/themes/<id>.json):
 * {
 *   "id": "carbon", "name": "Carbon", "author": "you",
 *   "description": "", "version": 1,
 *   "values": { "appearance.accentColor": "#8AB4F8", ... },
 *   "wallpaper": "/optional/path.jpg"
 * }
 */
class ThemeManager : public QAbstractListModel
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Themes)
    QML_SINGLETON

    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)
    Q_PROPERTY(QString currentThemeId READ currentThemeId NOTIFY currentThemeChanged)

public:
    enum Roles {
        ThemeIdRole = Qt::UserRole + 1,
        NameRole,
        AuthorRole,
        DescriptionRole,
        AccentRole,
        SurfaceRole,
        IsDarkRole,
        IsBuiltinRole,
        IsCurrentRole,
        FilePathRole,
        WallpaperRole,
        KeyCountRole,
    };
    Q_ENUM(Roles)

    explicit ThemeManager(QObject *parent = nullptr);

    static ThemeManager *global();
    static ThemeManager *create(QQmlEngine *, QJSEngine *);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString currentThemeId() const { return m_currentThemeId; }

    /** Applies every owned key in one transaction. Undo restores all of them. */
    Q_INVOKABLE bool apply(const QString &themeId);
    /** Snapshots the current appearance into a new user theme; returns its id. */
    Q_INVOKABLE QString saveCurrentAs(const QString &name, const QString &author = {});
    Q_INVOKABLE QString importTheme(const QString &fileUrl);
    Q_INVOKABLE bool exportTheme(const QString &themeId, const QString &fileUrl);
    Q_INVOKABLE bool removeTheme(const QString &themeId);
    Q_INVOKABLE void reload();

    /** Keys a theme is allowed to touch. Everything else is user territory. */
    static QStringList ownedKeys();

    void setNotifier(DBusNotifier *notifier) { m_notifier = notifier; }

signals:
    void countChanged();
    void currentThemeChanged();
    void themeApplied(const QString &themeId);
    void error(const QString &message);

private:
    struct Theme {
        QString id;
        QString name;
        QString author;
        QString description;
        QString filePath;   // empty for built-ins
        QString wallpaper;
        QJsonObject values;
        bool builtin = false;
    };

    void loadBuiltins();
    void loadUserThemes();
    void syncCurrentFromSettings();
    int indexOfTheme(const QString &themeId) const;
    static QString slugify(const QString &name);

    QList<Theme> m_themes;
    QString m_currentThemeId;
    QFileSystemWatcher m_watcher;
    DBusNotifier *m_notifier = nullptr;
};

} // namespace gf
