#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QString>

namespace gf {

class SettingsStore;

/**
 * ShellConfigModel owns the shell surfaces that are not the bar: notification
 * banners and the volume/brightness OSD.
 *
 * The bar itself lives under `appearance.sidebar.*`, which is what Quickshell
 * reads; it used to be described a second time here under `desktop.panel.*`,
 * where most values had no effect at all.
 */
class ShellConfigModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QString osdAnchor READ osdAnchor WRITE setOsdAnchor NOTIFY osdAnchorChanged)
    Q_PROPERTY(QString osdStyle READ osdStyle WRITE setOsdStyle NOTIFY osdStyleChanged)
    Q_PROPERTY(QString wallpaperHub READ wallpaperHub WRITE setWallpaperHub NOTIFY wallpaperHubChanged)

public:
    explicit ShellConfigModel(QObject *parent = nullptr);

    static ShellConfigModel *create(QQmlEngine *, QJSEngine *);
    static ShellConfigModel *global();

    QString osdAnchor() const;
    Q_INVOKABLE void setOsdAnchor(const QString &anchor);

    QString osdStyle() const;
    Q_INVOKABLE void setOsdStyle(const QString &style);

    QString wallpaperHub() const;
    Q_INVOKABLE void setWallpaperHub(const QString &hub);

    // Как и на странице эффектов: WRITE у Q_PROPERTY позволяет присвоить
    // свойство, но не позволяет позвать сеттер методом. Страница OSD зовёт
    // их методами, и оба её переключателя молча ничего не делали.
    Q_INVOKABLE void resetToDefaults();

signals:
    void osdAnchorChanged();
    void osdStyleChanged();
    void wallpaperHubChanged();

private:
    void reloadFromStore();
    SettingsStore *m_store = nullptr;
    bool m_inInternalUpdate = false;
};

} // namespace gf
