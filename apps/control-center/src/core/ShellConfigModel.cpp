#include "ShellConfigModel.h"
#include "SettingsStore.h"
#include <QStringList>

namespace gf {

namespace {

struct ScopedGuard {
    bool &flag;
    ScopedGuard(bool &f) : flag(f) { flag = true; }
    ~ScopedGuard() { flag = false; }
};

const QStringList kWallpaperHubs = {
    QStringLiteral("quickswitcher"),
    QStringLiteral("qml"),
};

} // namespace

ShellConfigModel::ShellConfigModel(QObject *parent)
    : QObject(parent)
    , m_store(SettingsStore::instance())
{
    if (m_store) {
        connect(m_store, &SettingsStore::changed, this, [this](const QString &path) {
            if (path.startsWith(QLatin1String("desktop.osd.")) ||
                path == QLatin1String("desktop.wallpaperHub") ||
                path.startsWith(QLatin1String("desktop.notifications."))) {
                reloadFromStore();
            }
        });
    }
}

ShellConfigModel *ShellConfigModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

ShellConfigModel *ShellConfigModel::global()
{
    static ShellConfigModel *instance = new ShellConfigModel();
    return instance;
}

QString ShellConfigModel::osdAnchor() const
{
    if (!m_store)
        return QStringLiteral("topRight");
    if (m_store->value(QStringLiteral("desktop.osd.anchor")).isValid())
        return m_store->value(QStringLiteral("desktop.osd.anchor")).toString();
    const QString notifPos = m_store->value(QStringLiteral("desktop.notifications.position")).toString();
    return notifPos.isEmpty() ? QStringLiteral("topRight") : notifPos;
}

void ShellConfigModel::setOsdAnchor(const QString &anchor)
{
    if (!m_store || osdAnchor() == anchor)
        return;
    ScopedGuard guard(m_inInternalUpdate);
    m_store->setValue(QStringLiteral("desktop.osd.anchor"), anchor);
    m_store->setValue(QStringLiteral("desktop.notifications.position"), anchor);
    emit osdAnchorChanged();
}

QString ShellConfigModel::osdStyle() const
{
    if (!m_store)
        return QStringLiteral("compact");
    const QString style = m_store->value(QStringLiteral("desktop.osd.style")).toString();
    return style.isEmpty() ? QStringLiteral("compact") : style;
}

void ShellConfigModel::setOsdStyle(const QString &style)
{
    if (!m_store || osdStyle() == style)
        return;
    ScopedGuard guard(m_inInternalUpdate);
    m_store->setValue(QStringLiteral("desktop.osd.style"), style);
    emit osdStyleChanged();
}

QString ShellConfigModel::wallpaperHub() const
{
    if (!m_store)
        return QStringLiteral("quickswitcher");
    const QString hub = m_store->value(QStringLiteral("desktop.wallpaperHub")).toString();
    return kWallpaperHubs.contains(hub) ? hub : QStringLiteral("quickswitcher");
}

void ShellConfigModel::setWallpaperHub(const QString &hub)
{
    // Значение уходит в скрипт запуска как есть, поэтому чужое сюда не пускаем:
    // опечатка оставила бы Super+W без действия вовсе.
    if (!m_store || !kWallpaperHubs.contains(hub) || wallpaperHub() == hub)
        return;
    ScopedGuard guard(m_inInternalUpdate);
    m_store->setValue(QStringLiteral("desktop.wallpaperHub"), hub);
    emit wallpaperHubChanged();
}

void ShellConfigModel::resetToDefaults()
{
    setOsdAnchor(QStringLiteral("topRight"));
    setOsdStyle(QStringLiteral("compact"));
    setWallpaperHub(QStringLiteral("quickswitcher"));
}

void ShellConfigModel::reloadFromStore()
{
    if (m_inInternalUpdate)
        return;
    emit osdAnchorChanged();
    emit osdStyleChanged();
    emit wallpaperHubChanged();
}

} // namespace gf
