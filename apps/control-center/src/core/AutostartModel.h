#pragma once

#include <QAbstractListModel>
#include <QProcess>
#include <QVariantList>
#include <QtQml/qqml.h>

namespace gf {

struct AutostartEntry {
    QString id;       // filename (e.g. org.kde.spectacle.desktop)
    QString name;     // Name=
    QString icon;     // Icon=
    bool enabled;     // Hidden=false or true
};

class AutostartModel : public QAbstractListModel {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(int count READ rowCount NOTIFY changed)

public:
    enum Roles {
        IdRole = Qt::UserRole + 1,
        NameRole,
        IconRole,
        EnabledRole
    };

    explicit AutostartModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void setEnabled(const QString &id, bool enabled);

    /// Copies an installed application's desktop entry into ~/.config/autostart.
    /// System-wide entries under /etc/xdg are never touched (I11).
    Q_INVOKABLE bool addApplication(const QString &desktopId);

    /// Removes an entry this app added. Returns false for anything else.
    Q_INVOKABLE bool removeApplication(const QString &id);

    /// Desktop entries not in autostart yet, as {id, name} maps.
    Q_INVOKABLE QVariantList candidates() const;

signals:
    void changed();
    void operationResult(bool success, const QString &message);

private:
    QList<AutostartEntry> m_entries;
};

} // namespace gf
