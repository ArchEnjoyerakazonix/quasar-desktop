#pragma once

#include <QAbstractListModel>
#include <QQmlEngine>
#include <vector>

#include "PageEntry.h"

class PageModel : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("Obtain the instance from Pages.model")

public:
    enum Roles {
        IdRole = Qt::UserRole + 1,
        CategoryIdRole,
        TitleRole,
        SubtitleRole,
        IconRole,
        ComponentRole,
        KeywordsRole,
        PhaseRole,
        IsCategoryRole,
        EnabledRole,
    };
    Q_ENUM(Roles)

    using QAbstractListModel::QAbstractListModel;

    int rowCount(const QModelIndex &parent = {}) const override
    {
        return parent.isValid() ? 0 : static_cast<int>(m_entries.size());
    }

    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    void setEntries(std::vector<gf::PageEntry> entries);
    const std::vector<gf::PageEntry> &entries() const { return m_entries; }

private:
    std::vector<gf::PageEntry> m_entries;
};
