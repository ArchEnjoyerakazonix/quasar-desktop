#pragma once

#include <QAbstractListModel>
#include <QString>
#include <QVector>
#include <QtQml/qqml.h>

namespace gf {

/**
 * The live list of windows for the switcher, one row per window.
 *
 * Keyed by the Hyprland window address, which is what makes this a window
 * switcher rather than an application switcher: three terminals are three rows
 * with three titles, not one entry for "kitty".
 *
 * The switcher module itself never calls the compositor -- it takes a model and
 * a config from its host. This is that model on the Control Center side.
 */
class WindowSwitcherModel : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QString scope READ scope WRITE setScope NOTIFY scopeChanged)
    Q_PROPERTY(bool includeMinimized READ includeMinimized WRITE setIncludeMinimized
                   NOTIFY includeMinimizedChanged)
    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)

public:
    enum Roles {
        AddressRole = Qt::UserRole + 1,  // unique per window, the identity we act on
        AppIdRole,                       // window class; shared by sibling windows
        TitleRole,
        WorkspaceRole,
        WorkspaceNameRole,
        MonitorRole,
        MinimizedRole,
        FloatingRole,
        ThumbnailRole,
    };
    Q_ENUM(Roles)

    explicit WindowSwitcherModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString scope() const { return m_scope; }
    void setScope(const QString &scope);

    bool includeMinimized() const { return m_includeMinimized; }
    void setIncludeMinimized(bool include);

    /** Re-read the window list from the compositor. */
    Q_INVOKABLE void refresh();

    /**
     * Populate from raw `hyprctl -j clients` / `activewindow` output.
     *
     * Separated from refresh() so the filtering and ordering rules can be
     * tested against fixed JSON instead of whatever happens to be on screen.
     */
    void setFromJson(const QByteArray &clientsJson, const QByteArray &activeJson);

    /** Focus the window at @p row. Returns false if the row is gone. */
    Q_INVOKABLE bool activate(int row);

    /** Close the window at @p row without focusing it first. */
    Q_INVOKABLE bool closeWindow(int row);

    /** Row of the window that currently has focus, or -1. */
    Q_INVOKABLE int activeRow() const;

    /**
     * The dispatch calls this model issues, exposed so their exact syntax is
     * under test. This compositor takes Lua dispatch calls: the classic
     * `hyprctl dispatch focuswindow address:0x…` form is a syntax error on it
     * and fails silently from the model's point of view.
     */
    static QString focusCommand(const QString &address);
    static QString closeCommand(const QString &address);

Q_SIGNALS:
    void scopeChanged();
    void includeMinimizedChanged();
    void countChanged();
    void refreshFailed(const QString &reason);

private:
    struct Window {
        QString address;
        QString appId;
        QString title;
        int workspace = 0;
        QString workspaceName;
        QString monitor;
        bool minimized = false;
        bool floating = false;
    };

    QVector<Window> m_windows;
    QString m_scope = QStringLiteral("currentWorkspace");
    bool m_includeMinimized = true;
    QString m_activeAddress;
};

} // namespace gf
