#include "ImeModel.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusReply>
#include <QLoggingCategory>
#include <QProcess>
#include <QStandardPaths>
#include <QTimer>

Q_LOGGING_CATEGORY(lcIme, "quasar.ime")

namespace gf {

namespace {

constexpr auto kService = "org.fcitx.Fcitx5";
constexpr auto kPath = "/controller";
constexpr auto kInterface = "org.fcitx.Fcitx.Controller1";

QDBusInterface controller()
{
    return QDBusInterface(QLatin1String(kService), QLatin1String(kPath),
                          QLatin1String(kInterface), QDBusConnection::sessionBus());
}

/// One entry of `AvailableInputMethods() -> a(ssssssb)`.
struct ImDescriptor {
    QString uniqueName;
    QString name;
    QString nativeName;
    QString icon;
    QString label;
    QString languageCode;
    bool configurable = false;
};

QHash<QString, ImDescriptor> describeInputMethods(QDBusInterface &iface)
{
    QHash<QString, ImDescriptor> out;
    const QDBusMessage reply = iface.call(QStringLiteral("AvailableInputMethods"));
    if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty())
        return out;

    QDBusArgument arg = reply.arguments().first().value<QDBusArgument>();
    arg.beginArray();
    while (!arg.atEnd()) {
        ImDescriptor d;
        arg.beginStructure();
        arg >> d.uniqueName >> d.name >> d.nativeName >> d.icon >> d.label >> d.languageCode >> d.configurable;
        arg.endStructure();
        out.insert(d.uniqueName, d);
    }
    arg.endArray();
    return out;
}

/// The input methods actually enabled in \a group, in the user's order:
/// `InputMethodGroupInfo(s) -> s, a(ss)`.
QList<QPair<QString, QString>> groupMembers(QDBusInterface &iface, const QString &group)
{
    QList<QPair<QString, QString>> out;
    const QDBusMessage reply = iface.call(QStringLiteral("InputMethodGroupInfo"), group);
    if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().size() < 2)
        return out;

    QDBusArgument arg = reply.arguments().at(1).value<QDBusArgument>();
    arg.beginArray();
    while (!arg.atEnd()) {
        QString name;
        QString layout;
        arg.beginStructure();
        arg >> name >> layout;
        arg.endStructure();
        out.append({name, layout});
    }
    arg.endArray();
    return out;
}

} // namespace

static ImeModel *s_imeInstance = nullptr;

ImeModel::ImeModel(QObject *parent)
    : QObject(parent)
{
    s_imeInstance = this;
    queryFcitx5();
}

ImeModel *ImeModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

ImeModel *ImeModel::global()
{
    if (!s_imeInstance)
        s_imeInstance = new ImeModel();
    return s_imeInstance;
}

void ImeModel::queryFcitx5()
{
    m_daemonInstalled = !QStandardPaths::findExecutable(QStringLiteral("fcitx5")).isEmpty();

    QDBusInterface iface = controller();
    m_isRunning = iface.isValid();

    m_availableInputMethods.clear();
    m_currentInputMethod.clear();
    m_currentGroup.clear();

    if (!m_isRunning) {
        emit stateChanged();
        return;
    }

    const QDBusReply<QString> group = iface.call(QStringLiteral("CurrentInputMethodGroup"));
    if (group.isValid())
        m_currentGroup = group.value();

    const QDBusReply<QString> current = iface.call(QStringLiteral("CurrentInputMethod"));
    if (current.isValid())
        m_currentInputMethod = current.value();

    const QHash<QString, ImDescriptor> known = describeInputMethods(iface);
    const QList<QPair<QString, QString>> members = groupMembers(iface, m_currentGroup);

    // fcitx5 reports an empty current method until the first switch; the first
    // entry of the group is the one in effect then.
    if (m_currentInputMethod.isEmpty() && !members.isEmpty())
        m_currentInputMethod = members.first().first;

    for (const auto &member : members) {
        const ImDescriptor d = known.value(member.first);
        QVariantMap m;
        m[QStringLiteral("id")] = member.first;
        m[QStringLiteral("name")] = d.name.isEmpty() ? member.first : d.name;
        m[QStringLiteral("nativeName")] = d.nativeName;
        m[QStringLiteral("languageCode")] = d.languageCode;
        m[QStringLiteral("layout")] = member.second.isEmpty() ? d.label : member.second;
        m[QStringLiteral("isCurrent")] = (member.first == m_currentInputMethod);
        m_availableInputMethods.append(m);
    }

    emit stateChanged();
}

void ImeModel::refresh()
{
    queryFcitx5();
}

void ImeModel::setCurrentInputMethod(const QString &uniqueName)
{
    QDBusInterface iface = controller();
    if (!iface.isValid()) {
        emit operationResult(false, tr("fcitx5 is not running"));
        return;
    }

    const QDBusMessage reply = iface.call(QStringLiteral("SetCurrentIM"), uniqueName);
    const bool ok = (reply.type() == QDBusMessage::ReplyMessage);
    if (!ok)
        qCWarning(lcIme) << "SetCurrentIM failed:" << reply.errorMessage();

    emit operationResult(ok, ok ? tr("Input method switched") : tr("Could not switch the input method"));
    queryFcitx5();
}

void ImeModel::restartDaemon()
{
    QDBusInterface iface = controller();
    if (iface.isValid()) {
        iface.call(QStringLiteral("Restart"));
    } else {
        QProcess::startDetached(QStringLiteral("fcitx5"), {QStringLiteral("-d")});
    }
    QTimer::singleShot(1500, this, &ImeModel::queryFcitx5);
}

void ImeModel::toggleDaemon(bool enable)
{
    QDBusInterface iface = controller();
    if (enable) {
        if (!iface.isValid())
            QProcess::startDetached(QStringLiteral("fcitx5"), {QStringLiteral("-d")});
    } else if (iface.isValid()) {
        iface.call(QStringLiteral("Exit"));
    }
    QTimer::singleShot(1500, this, &ImeModel::queryFcitx5);
}

} // namespace gf
