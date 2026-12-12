#pragma once

#include <QAbstractListModel>
#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>

namespace gf {

struct DbusLogEntry {
    QString timestamp;
    QString type;       // "Signal", "MethodCall", "Status"
    QString interface;
    QString member;
    QString details;
};

class DbusDebugModel : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(int entryCount READ entryCount NOTIFY entriesChanged)
    Q_PROPERTY(bool isConnected READ isConnected NOTIFY statusChanged)

public:
    enum Roles {
        TimestampRole = Qt::UserRole + 1,
        TypeRole,
        InterfaceRole,
        MemberRole,
        DetailsRole
    };

    explicit DbusDebugModel(QObject *parent = nullptr);

    static DbusDebugModel *create(QQmlEngine *, QJSEngine *);
    static DbusDebugModel *global();

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    int entryCount() const { return m_entries.size(); }
    bool isConnected() const { return m_isConnected; }

    Q_INVOKABLE void clearLogs();
    Q_INVOKABLE void emitTestDebugSignal(const QString &payload);

signals:
    void entriesChanged();
    void statusChanged();

private:
    void logMessage(const QString &type, const QString &iface, const QString &member, const QString &details);

    QList<DbusLogEntry> m_entries;
    bool m_isConnected = true;
};

} // namespace gf
