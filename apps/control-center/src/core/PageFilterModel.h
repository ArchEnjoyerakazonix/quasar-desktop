#pragma once

#include <QQmlEngine>
#include <QSortFilterProxyModel>

class PageFilterModel : public QSortFilterProxyModel
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QString category READ category WRITE setCategory NOTIFY categoryChanged)
    Q_PROPERTY(QString query READ query WRITE setQuery NOTIFY queryChanged)
    Q_PROPERTY(bool categoriesOnly READ categoriesOnly WRITE setCategoriesOnly NOTIFY categoriesOnlyChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)

public:
    explicit PageFilterModel(QObject *parent = nullptr);

    QString category() const { return m_category; }
    QString query() const { return m_query; }
    bool categoriesOnly() const { return m_categoriesOnly; }
    int count() const { return rowCount(); }

    void setCategory(const QString &value);
    void setQuery(const QString &value);
    void setCategoriesOnly(bool value);

    Q_INVOKABLE QString idAt(int row) const;

signals:
    void categoryChanged();
    void queryChanged();
    void categoriesOnlyChanged();
    void countChanged();

protected:
    bool filterAcceptsRow(int row, const QModelIndex &parent) const override;

private:
    QString m_category;
    QString m_query;
    bool m_categoriesOnly = false;
};
