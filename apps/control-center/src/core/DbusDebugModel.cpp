#include "DbusDebugModel.h"

#include <QDateTime>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QLoggingCategory>

Q_LOGGING_CATEGORY(lcDbusDbg, "quasar.dbusdebug")

namespace gf {

static DbusDebugModel *s_dbusDbgInst = nullptr;

DbusDebugModel::DbusDebugModel(QObject *parent)
    : QAbstractListModel(parent)
{
    s_dbusDbgInst = this;
    logMessage(QStringLiteral("Status"), QStringLiteral("org.quasar.Settings1"), QStringLiteral("Registered"), QStringLiteral("Bus connected at /org/quasar/Settings"));
    logMessage(QStringLiteral("Status"), QStringLiteral("org.quasar.Debug1"), QStringLiteral("Ready"), QStringLiteral("Debug monitor listening"));
}

DbusDebugModel *DbusDebugModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

DbusDebugModel *DbusDebugModel::global()
{
    if (!s_dbusDbgInst)
        s_dbusDbgInst = new DbusDebugModel();
    return s_dbusDbgInst;
}

int DbusDebugModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid()) return 0;
    return m_entries.size();
}

QVariant DbusDebugModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_entries.size())
        return QVariant();

    const auto &e = m_entries.at(index.row());
    switch (role) {
    case TimestampRole: return e.timestamp;
    case TypeRole: return e.type;
    case InterfaceRole: return e.interface;
    case MemberRole: return e.member;
    case DetailsRole: return e.details;
    }
    return QVariant();
}

QHash<int, QByteArray> DbusDebugModel::roleNames() const
{
    return {
        {TimestampRole, "timestamp"},
        {TypeRole, "type"},
        {InterfaceRole, "interface"},
        {MemberRole, "member"},
        {DetailsRole, "details"}
    };
}

void DbusDebugModel::clearLogs()
{
    beginResetModel();
    m_entries.clear();
    endResetModel();
    emit entriesChanged();
}

void DbusDebugModel::logMessage(const QString &type, const QString &iface, const QString &member, const QString &details)
{
    beginInsertRows(QModelIndex(), 0, 0);
    DbusLogEntry entry;
    entry.timestamp = QDateTime::currentDateTime().toString(QStringLiteral("hh:mm:ss.zzz"));
    entry.type = type;
    entry.interface = iface;
    entry.member = member;
    entry.details = details;
    m_entries.prepend(entry);
    if (m_entries.size() > 200) m_entries.removeLast();
    endInsertRows();
    emit entriesChanged();
}

void DbusDebugModel::emitTestDebugSignal(const QString &payload)
{
    // Conforms strictly to I18: Debug events emitted under org.quasar.Debug1, never impersonating Settings1
    QDBusMessage msg = QDBusMessage::createSignal(
        QStringLiteral("/org/quasar/Debug"),
        QStringLiteral("org.quasar.Debug1"),
        QStringLiteral("TestSignalEmitted")
    );
    msg << payload;
    QDBusConnection::sessionBus().send(msg);

    logMessage(QStringLiteral("Signal"), QStringLiteral("org.quasar.Debug1"), QStringLiteral("TestSignalEmitted"), payload);
}

} // namespace gf
