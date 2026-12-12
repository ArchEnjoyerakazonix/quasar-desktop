#include "PageFilterModel.h"
#include "PageModel.h"

PageFilterModel::PageFilterModel(QObject *parent)
    : QSortFilterProxyModel(parent)
{
    setDynamicSortFilter(true);
    connect(this, &QAbstractItemModel::rowsInserted, this, &PageFilterModel::countChanged);
    connect(this, &QAbstractItemModel::rowsRemoved,  this, &PageFilterModel::countChanged);
    connect(this, &QAbstractItemModel::modelReset,   this, &PageFilterModel::countChanged);
}

void PageFilterModel::setCategory(const QString &value)
{
    if (m_category == value)
        return;
    m_category = value;
    invalidateFilter();
    emit categoryChanged();
    emit countChanged();
}

void PageFilterModel::setQuery(const QString &value)
{
    if (m_query == value)
        return;
    m_query = value;
    invalidateFilter();
    emit queryChanged();
    emit countChanged();
}

void PageFilterModel::setCategoriesOnly(bool value)
{
    if (m_categoriesOnly == value)
        return;
    m_categoriesOnly = value;
    invalidateFilter();
    emit categoriesOnlyChanged();
    emit countChanged();
}

QString PageFilterModel::idAt(int row) const
{
    if (row < 0 || row >= rowCount())
        return {};
    return index(row, 0).data(PageModel::IdRole).toString();
}

bool PageFilterModel::filterAcceptsRow(int row, const QModelIndex &parent) const
{
    if (!sourceModel())
        return false;

    const QModelIndex idx = sourceModel()->index(row, 0, parent);
    const bool isCategory = idx.data(PageModel::IsCategoryRole).toBool();

    if (m_categoriesOnly)
        return isCategory;

    const QString needle = m_query.trimmed();
    if (!needle.isEmpty()) {
        if (isCategory)
            return false;
        const auto hit = [&needle](const QString &hay) {
            return hay.contains(needle, Qt::CaseInsensitive);
        };
        if (hit(idx.data(PageModel::TitleRole).toString())
            || hit(idx.data(PageModel::SubtitleRole).toString())
            || hit(idx.data(PageModel::IdRole).toString()))
            return true;
        const QStringList keywords = idx.data(PageModel::KeywordsRole).toStringList();
        return std::any_of(keywords.cbegin(), keywords.cend(), hit);
    }

    if (!m_category.isEmpty()) {
        const QString pageId = idx.data(PageModel::IdRole).toString();
        if (pageId.count(QLatin1Char('/')) != 1)
            return false;
        return !isCategory && idx.data(PageModel::CategoryIdRole).toString() == m_category;
    }

    return !isCategory;
}
