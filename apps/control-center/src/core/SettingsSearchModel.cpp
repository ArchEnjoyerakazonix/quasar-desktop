#include "SettingsSearchModel.h"

#include "PageRegistry.h"
#include "SettingsSchema.h"

#include <QLoggingCategory>
#include <QQmlEngine>

#include <algorithm>

Q_LOGGING_CATEGORY(lcSearch, "quasar.search")

namespace gf {

namespace {

/// "appearance.sidebar.showDividers" -> "Show dividers", used when the schema
/// has no human title for a key.
QString humanise(const QString &key)
{
    QString leaf = key.section(QLatin1Char('.'), -1);
    QString out;
    for (int i = 0; i < leaf.size(); ++i) {
        const QChar c = leaf.at(i);
        if (i > 0 && c.isUpper() && !leaf.at(i - 1).isUpper())
            out += QLatin1Char(' ');
        out += c;
    }
    if (!out.isEmpty())
        out[0] = out.at(0).toUpper();
    return out;
}

} // namespace

SettingsSearchModel::SettingsSearchModel(QObject *parent)
    : QAbstractListModel(parent)
{
}

void SettingsSearchModel::buildIndex()
{
    if (!m_registry)
        m_registry = PageRegistry::global();
    if (!m_registry || !m_index.isEmpty())
        return;

    const SettingsSchema &schema = SettingsSchema::instance();
    for (const QString &key : schema.allPaths()) {
        const SchemaEntry *e = schema.entry(key);
        if (!e || e->type == QLatin1String("object"))
            continue;

        const QString pageId = m_registry->pageForSetting(key);
        if (pageId.isEmpty())
            continue;   // a key nothing surfaces yet is not worth offering

        Entry entry;
        entry.key = key;
        entry.title = (e->title.isEmpty() ? humanise(key) : e->title);
        entry.keywords = e->keywords;

        entry.pageId = pageId;
        const QVariantMap page = m_registry->page(pageId);
        entry.pageTitle = page.value(QStringLiteral("title")).toString();
        entry.symbol = page.value(QStringLiteral("icon")).toString();

        // Breadcrumb-style location, so two similar rows can be told apart.
        QStringList crumbs;
        QString acc;
        const QStringList parts = pageId.split(QLatin1Char('/'), Qt::SkipEmptyParts);
        for (const QString &part : parts) {
            acc = acc.isEmpty() ? part : acc + QLatin1Char('/') + part;
            const QString title = m_registry->page(acc).value(QStringLiteral("title")).toString();
            if (!title.isEmpty())
                crumbs << title;
        }
        entry.pagePath = crumbs.join(QStringLiteral(" › "));

        m_index.append(entry);
    }

    qCInfo(lcSearch) << "indexed" << m_index.size() << "settings";
}

void SettingsSearchModel::applyQuery()
{
    buildIndex();

    beginResetModel();
    m_matches.clear();

    const QString needle = m_query.trimmed();
    if (!needle.isEmpty()) {
        struct Hit { int row; int score; };
        QVector<Hit> hits;

        for (int i = 0; i < m_index.size(); ++i) {
            const Entry &e = m_index.at(i);
            int score = -1;

            if (e.title.startsWith(needle, Qt::CaseInsensitive))
                score = 0;
            else if (e.title.contains(needle, Qt::CaseInsensitive))
                score = 1;
            else if (std::any_of(e.keywords.cbegin(), e.keywords.cend(),
                                 [&needle](const QString &k) { return k.contains(needle, Qt::CaseInsensitive); }))
                score = 2;
            else if (e.key.contains(needle, Qt::CaseInsensitive))
                score = 3;

            if (score >= 0)
                hits.append({ i, score });
        }

        std::stable_sort(hits.begin(), hits.end(),
                         [](const Hit &a, const Hit &b) { return a.score < b.score; });

        for (const Hit &hit : hits) {
            if (m_matches.size() >= m_limit)
                break;
            m_matches.append(hit.row);
        }
    }

    endResetModel();
    emit countChanged();
}

int SettingsSearchModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_matches.size();
}

QVariant SettingsSearchModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_matches.size())
        return {};

    const Entry &e = m_index.at(m_matches.at(index.row()));
    switch (role) {
    case KeyRole:       return e.key;
    case TitleRole:     return e.title;
    case PageIdRole:    return e.pageId;
    case PageTitleRole: return e.pageTitle;
    case PagePathRole:  return e.pagePath;
    case SymbolRole:    return e.symbol;
    default:            return {};
    }
}

QHash<int, QByteArray> SettingsSearchModel::roleNames() const
{
    return {
        { KeyRole,       "key" },
        { TitleRole,     "title" },
        { PageIdRole,    "pageId" },
        { PageTitleRole, "pageTitle" },
        { PagePathRole,  "pagePath" },
        { SymbolRole,    "symbol" },
    };
}

void SettingsSearchModel::setQuery(const QString &query)
{
    if (m_query == query)
        return;
    m_query = query;
    emit queryChanged();
    applyQuery();
}

void SettingsSearchModel::setLimit(int limit)
{
    if (m_limit == limit || limit <= 0)
        return;
    m_limit = limit;
    emit limitChanged();
    applyQuery();
}

QString SettingsSearchModel::keyAt(int row) const
{
    if (row < 0 || row >= m_matches.size())
        return {};
    return m_index.at(m_matches.at(row)).key;
}

QString SettingsSearchModel::pageIdAt(int row) const
{
    if (row < 0 || row >= m_matches.size())
        return {};
    return m_index.at(m_matches.at(row)).pageId;
}

} // namespace gf
