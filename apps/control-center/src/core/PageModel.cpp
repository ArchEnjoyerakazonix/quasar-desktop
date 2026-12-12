#include "PageModel.h"

QVariant PageModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= rowCount())
        return {};

    const gf::PageEntry &e = m_entries[static_cast<size_t>(index.row())];
    switch (role) {
    case IdRole:         return e.id;
    case CategoryIdRole: return e.categoryId;
    case TitleRole:      return e.title;
    case SubtitleRole:   return e.subtitle;
    case IconRole:       return e.icon;
    case ComponentRole:  return e.component;
    case KeywordsRole:   return e.keywords;
    case PhaseRole:      return e.phase;
    case IsCategoryRole: return e.isCategory;
    case EnabledRole:    return e.enabled;
    default:             return {};
    }
}

QHash<int, QByteArray> PageModel::roleNames() const
{
    return {
        { IdRole,         "id" },
        { CategoryIdRole, "categoryId" },
        { TitleRole,      "title" },
        { SubtitleRole,   "subtitle" },
        { IconRole,       "symbol" },
        { ComponentRole,  "component" },
        { KeywordsRole,   "keywords" },
        { PhaseRole,      "phase" },
        { IsCategoryRole, "isCategory" },
        { EnabledRole,    "enabled" },
    };
}

void PageModel::setEntries(std::vector<gf::PageEntry> entries)
{
    beginResetModel();
    m_entries = std::move(entries);
    endResetModel();
}
