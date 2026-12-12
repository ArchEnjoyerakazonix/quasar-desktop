#include "WindowSwitcherModel.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>

namespace gf {

namespace {

constexpr int kHyprctlTimeoutMs = 1000;

QByteArray hyprctl(const QStringList &args, bool *ok = nullptr)
{
    QProcess process;
    process.start(QStringLiteral("hyprctl"), args);
    const bool finished = process.waitForFinished(kHyprctlTimeoutMs);
    if (ok)
        *ok = finished && process.exitStatus() == QProcess::NormalExit && process.exitCode() == 0;
    if (!finished) {
        process.kill();
        process.waitForFinished(200);
        return {};
    }
    return process.readAllStandardOutput();
}

} // namespace

WindowSwitcherModel::WindowSwitcherModel(QObject *parent)
    : QAbstractListModel(parent)
{
    refresh();
}

int WindowSwitcherModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : static_cast<int>(m_windows.size());
}

QVariant WindowSwitcherModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_windows.size())
        return {};

    const Window &window = m_windows.at(index.row());
    switch (role) {
    case AddressRole:       return window.address;
    case AppIdRole:         return window.appId;
    case TitleRole:         return window.title;
    case WorkspaceRole:     return window.workspace;
    case WorkspaceNameRole: return window.workspaceName;
    case MonitorRole:       return window.monitor;
    case MinimizedRole:     return window.minimized;
    case FloatingRole:      return window.floating;
    // Live previews need a compositor screencopy; until that exists the styles
    // fall back to an app glyph, which they already do for an empty string.
    case ThumbnailRole:     return QString();
    default:                return {};
    }
}

QHash<int, QByteArray> WindowSwitcherModel::roleNames() const
{
    return {
        {AddressRole, "address"},
        {AppIdRole, "appId"},
        {TitleRole, "title"},
        {WorkspaceRole, "workspace"},
        {WorkspaceNameRole, "workspaceName"},
        {MonitorRole, "monitor"},
        {MinimizedRole, "minimized"},
        {FloatingRole, "floating"},
        {ThumbnailRole, "thumbnail"},
    };
}

void WindowSwitcherModel::setScope(const QString &scope)
{
    if (m_scope == scope)
        return;
    m_scope = scope;
    Q_EMIT scopeChanged();
    refresh();
}

void WindowSwitcherModel::setIncludeMinimized(bool include)
{
    if (m_includeMinimized == include)
        return;
    m_includeMinimized = include;
    Q_EMIT includeMinimizedChanged();
    refresh();
}

void WindowSwitcherModel::refresh()
{
    bool ok = false;
    const QByteArray clientsJson = hyprctl({QStringLiteral("-j"), QStringLiteral("clients")}, &ok);
    if (!ok) {
        Q_EMIT refreshFailed(QStringLiteral("hyprctl clients failed"));
        return;
    }

    // Which workspace and monitor count as "current" depends on what has focus,
    // so the scope filter needs the active window too.
    setFromJson(clientsJson,
                hyprctl({QStringLiteral("-j"), QStringLiteral("activewindow")}));
}

void WindowSwitcherModel::setFromJson(const QByteArray &clientsJson, const QByteArray &activeJson)
{
    const QJsonObject active = QJsonDocument::fromJson(activeJson).object();
    m_activeAddress = active.value(QStringLiteral("address")).toString();
    const int activeWorkspace =
        active.value(QStringLiteral("workspace")).toObject().value(QStringLiteral("id")).toInt();
    const QString activeMonitorName = active.value(QStringLiteral("monitor")).toString();

    QVector<Window> windows;
    const QJsonArray clients = QJsonDocument::fromJson(clientsJson).array();
    for (const QJsonValue &value : clients) {
        const QJsonObject client = value.toObject();

        Window window;
        window.address = client.value(QStringLiteral("address")).toString();
        if (window.address.isEmpty())
            continue;

        window.appId = client.value(QStringLiteral("class")).toString();
        window.title = client.value(QStringLiteral("title")).toString();
        window.floating = client.value(QStringLiteral("floating")).toBool();
        window.monitor = QString::number(client.value(QStringLiteral("monitor")).toInt());

        const QJsonObject workspace = client.value(QStringLiteral("workspace")).toObject();
        window.workspace = workspace.value(QStringLiteral("id")).toInt();
        window.workspaceName = workspace.value(QStringLiteral("name")).toString();

        // Hyprland has no "minimized": a window is hidden when it sits on a
        // special workspace or is explicitly mapped away.
        window.minimized = client.value(QStringLiteral("hidden")).toBool()
                           || window.workspaceName.startsWith(QStringLiteral("special"))
                           || !client.value(QStringLiteral("mapped")).toBool(true);

        if (!m_includeMinimized && window.minimized)
            continue;

        if (m_scope == QStringLiteral("currentWorkspace") && activeWorkspace != 0
            && window.workspace != activeWorkspace) {
            continue;
        }
        if (m_scope == QStringLiteral("currentMonitor") && !activeMonitorName.isEmpty()
            && window.monitor != activeMonitorName) {
            continue;
        }

        windows.append(window);
    }

    // Most recently focused first, so Tab lands on the previous window. Hyprland
    // reports focusHistoryID: 0 is the focused window, 1 the one before it.
    QVector<int> order;
    order.reserve(windows.size());
    for (const QJsonValue &value : clients) {
        const QJsonObject client = value.toObject();
        const QString address = client.value(QStringLiteral("address")).toString();
        for (int i = 0; i < windows.size(); ++i) {
            if (windows.at(i).address == address) {
                order.append(client.value(QStringLiteral("focusHistoryID")).toInt(999));
                break;
            }
        }
    }
    if (order.size() == windows.size()) {
        QVector<int> indices;
        for (int i = 0; i < windows.size(); ++i)
            indices.append(i);
        std::stable_sort(indices.begin(), indices.end(),
                         [&order](int a, int b) { return order.at(a) < order.at(b); });
        QVector<Window> sorted;
        sorted.reserve(windows.size());
        for (int i : indices)
            sorted.append(windows.at(i));
        windows = sorted;
    }

    beginResetModel();
    m_windows = windows;
    endResetModel();
    Q_EMIT countChanged();
}

QString WindowSwitcherModel::focusCommand(const QString &address)
{
    // Address, not class: focusing by class would jump to whichever window of
    // that application the compositor picked, which is the bug this model exists
    // to avoid.
    return QStringLiteral("hl.dsp.focus({window = 'address:%1'})").arg(address);
}

QString WindowSwitcherModel::closeCommand(const QString &address)
{
    return QStringLiteral("hl.dsp.window.close({ window = \"address:%1\" })").arg(address);
}

bool WindowSwitcherModel::activate(int row)
{
    if (row < 0 || row >= m_windows.size())
        return false;

    bool ok = false;
    hyprctl({QStringLiteral("dispatch"), focusCommand(m_windows.at(row).address)}, &ok);
    return ok;
}

bool WindowSwitcherModel::closeWindow(int row)
{
    if (row < 0 || row >= m_windows.size())
        return false;

    bool ok = false;
    hyprctl({QStringLiteral("dispatch"), closeCommand(m_windows.at(row).address)}, &ok);
    if (ok)
        refresh();
    return ok;
}

int WindowSwitcherModel::activeRow() const
{
    for (int i = 0; i < m_windows.size(); ++i) {
        if (m_windows.at(i).address == m_activeAddress)
            return i;
    }
    return -1;
}

} // namespace gf
