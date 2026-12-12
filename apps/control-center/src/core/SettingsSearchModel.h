#pragma once

#include <QAbstractListModel>
#include <QQmlEngine>
#include <QString>
#include <QStringList>
#include <QVector>

class PageRegistry;

namespace gf {

/// Search over individual settings, not just pages.
///
/// The schema already carries a title and search keywords for every settable
/// key, and pages.json says which page owns which part of the tree; this model
/// joins the two so a query like "blur" or "autohide" lands on the exact row.
class SettingsSearchModel : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QString query READ query WRITE setQuery NOTIFY queryChanged)
    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)
    Q_PROPERTY(int limit READ limit WRITE setLimit NOTIFY limitChanged)

public:
    enum Roles {
        KeyRole = Qt::UserRole + 1,
        TitleRole,
        PageIdRole,
        PageTitleRole,
        PagePathRole,
        SymbolRole,
    };
    Q_ENUM(Roles)

    explicit SettingsSearchModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString query() const { return m_query; }
    void setQuery(const QString &query);

    int limit() const { return m_limit; }
    void setLimit(int limit);

    Q_INVOKABLE QString keyAt(int row) const;
    Q_INVOKABLE QString pageIdAt(int row) const;

signals:
    void queryChanged();
    void countChanged();
    void limitChanged();

private:
    struct Entry {
        QString key;
        QString title;
        QStringList keywords;
        QString pageId;
        QString pageTitle;
        QString pagePath;
        QString symbol;
    };

    void buildIndex();
    void applyQuery();

    QVector<Entry> m_index;
    QVector<int> m_matches;
    QString m_query;
    int m_limit = 8;
    PageRegistry *m_registry = nullptr;
};

} // namespace gf
