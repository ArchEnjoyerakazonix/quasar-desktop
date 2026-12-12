#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>

namespace gf {

struct PortalStatusItem {
    QString id;          // "screencast", "camera", "location", "filechooser", "clipboard"
    QString name;        // "Screen Sharing / Cast"
    QString icon;
    QString persistence; // "Session-only (Ephemeral)", "Portal-controlled", "Persistent (PermissionStore)"
    bool isAvailable;
};

class PortalModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QVariantList portals READ portals NOTIFY portalsChanged)
    Q_PROPERTY(QString backendImplementation READ backendImplementation NOTIFY portalsChanged)

public:
    explicit PortalModel(QObject *parent = nullptr);

    static PortalModel *create(QQmlEngine *, QJSEngine *);
    static PortalModel *global();

    QVariantList portals() const { return m_portals; }
    QString backendImplementation() const { return m_backendImpl; }

    Q_INVOKABLE void refresh();

signals:
    void portalsChanged();

private:
    void probePortals();

    QVariantList m_portals;
    QString m_backendImpl = QStringLiteral("xdg-desktop-portal-kde / hyprland");
};

} // namespace gf
