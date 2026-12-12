#pragma once

#include <QAbstractListModel>
#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>

namespace gf {

enum class ConflictLevel {
    None,
    PotentialConflict,
    HardConflict,
    IntentionalOverride
};

struct ShortcutItem {
    int modmask = 0;
    QString modStr;
    QString key;
    QString dispatcher;
    QString arg;
    QString category;
    QString conflictState; // "none", "warning", "conflict", "override"
    QString conflictDetail;
    bool isUserCustom = false;
};

class ShortcutsModel : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(int totalBinds READ totalBinds NOTIFY bindsChanged)
    Q_PROPERTY(int conflictCount READ conflictCount NOTIFY bindsChanged)
    Q_PROPERTY(QString filterCategory READ filterCategory WRITE setFilterCategory NOTIFY filterChanged)
    Q_PROPERTY(QString searchQuery READ searchQuery WRITE setSearchQuery NOTIFY filterChanged)
    Q_PROPERTY(QStringList categories READ categories CONSTANT)

public:
    enum Roles {
        ModMaskRole = Qt::UserRole + 1,
        ModStrRole,
        KeyRole,
        DispatcherRole,
        ArgRole,
        CategoryRole,
        ConflictStateRole,
        ConflictDetailRole,
        IsUserCustomRole
    };

    explicit ShortcutsModel(QObject *parent = nullptr);

    static ShortcutsModel *create(QQmlEngine *, QJSEngine *);
    static ShortcutsModel *global();

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    int totalBinds() const { return m_allBinds.size(); }
    int conflictCount() const { return m_conflictCount; }
    QString filterCategory() const { return m_filterCategory; }
    void setFilterCategory(const QString &cat);
    QString searchQuery() const { return m_searchQuery; }
    void setSearchQuery(const QString &query);
    QStringList categories() const { return m_categories; }

    Q_INVOKABLE void refresh();

    /// Binds \a keyCombo (e.g. "SUPER + T") to a dispatcher, live and for the
    /// next session. Overrides live in a Quasar-owned Lua file that the
    /// user's config sources; their own keybinds are never edited (I1/I9).
    Q_INVOKABLE bool setBinding(const QString &modStr, const QString &key,
                                const QString &dispatcher, const QString &arg);

    /// Removes a binding this app added, restoring whatever the config declares.
    Q_INVOKABLE bool removeBinding(const QString &modStr, const QString &key);

    /// True when the combination is already taken by another action.
    Q_INVOKABLE QString conflictFor(const QString &modStr, const QString &key) const;

signals:
    void bindsChanged();
    void filterChanged();
    void bindingResult(bool success, const QString &message);

private:
    void fetchBinds();
    void analyzeConflicts();
    void updateFilteredList();
    QString categorizeBind(const QString &dispatcher, const QString &arg) const;
    void persistOverridesToLua();
    void ensureHookSourcesOverrides();
    QVariantMap storedOverrides() const;
    QString decodeModMask(int mask) const;

    QList<ShortcutItem> m_allBinds;
    QList<ShortcutItem> m_filteredBinds;
    int m_conflictCount = 0;
    QString m_filterCategory = QStringLiteral("All");
    QString m_searchQuery;
    QStringList m_categories;
};

} // namespace gf
