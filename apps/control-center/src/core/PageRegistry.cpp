#include "PageRegistry.h"

#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLoggingCategory>

Q_LOGGING_CATEGORY(lcRegistry, "quasar.registry")

namespace {
constexpr auto kManifest = ":/qt/qml/Quasar/Core/data/pages.json";
PageRegistry *s_instance = nullptr;
}

PageRegistry::PageRegistry(QObject *parent)
    : QObject(parent)
    , m_model(new PageModel(this))
{
    loadManifest(QString::fromLatin1(kManifest));
    if (!s_instance)
        s_instance = this;
}

PageRegistry *PageRegistry::global()
{
    if (!s_instance)
        s_instance = new PageRegistry();
    return s_instance;
}

void PageRegistry::loadManifest(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        qCCritical(lcRegistry) << "cannot open navigation manifest" << path;
        return;
    }

    QJsonParseError error{};
    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll(), &error);
    if (error.error != QJsonParseError::NoError) {
        qCCritical(lcRegistry) << "malformed manifest:" << error.errorString();
        return;
    }

    std::vector<gf::PageEntry> entries;
    m_index.clear();

    const QJsonArray categories = doc.object().value("categories").toArray();
    for (const QJsonValue &cv : categories) {
        const QJsonObject c = cv.toObject();

        gf::PageEntry category;
        category.id         = c.value("id").toString();
        category.categoryId = category.id;
        category.title      = c.value("title").toString();
        category.subtitle   = c.value("subtitle").toString();
        category.icon       = c.value("icon").toString();
        category.phase      = c.value("phase").toString("P2");
        category.isCategory = true;
        for (const QJsonValue &k : c.value("settings").toArray())
            category.settings << k.toString();
        // a category with no dedicated component renders the generic landing page
        category.component  = c.value("component").toString("CategoryLandingPage");

        m_index.insert(category.id, static_cast<int>(entries.size()));
        entries.push_back(category);

        for (const QJsonValue &pv : c.value("pages").toArray()) {
            const QJsonObject p = pv.toObject();

            gf::PageEntry page;
            page.categoryId = category.id;
            page.id         = category.id + QLatin1Char('/') + p.value("id").toString();
            page.title      = p.value("title").toString();
            page.subtitle   = p.value("subtitle").toString();
            page.icon       = p.value("icon").toString();
            page.component  = p.value("component").toString();
            page.phase      = p.value("phase").toString("P4");
            page.enabled    = p.value("enabled").toBool(true);
            for (const QJsonValue &k : p.value("keywords").toArray())
                page.keywords << k.toString();
            for (const QJsonValue &k : p.value("settings").toArray())
                page.settings << k.toString();

            m_index.insert(page.id, static_cast<int>(entries.size()));
            entries.push_back(page);
        }
    }

    qCInfo(lcRegistry) << "loaded" << entries.size() << "navigation entries";
    m_model->setEntries(std::move(entries));
}

QString PageRegistry::pageForSetting(const QString &key) const
{
    // Longest matching prefix wins, so "appearance.sidebar.position" lands on
    // the taskbar layout page rather than on a broader owner.
    QString best;
    int bestLength = -1;
    for (const gf::PageEntry &e : m_model->entries()) {
        for (const QString &prefix : e.settings) {
            if (key != prefix && !key.startsWith(prefix + QLatin1Char('.')))
                continue;
            if (prefix.length() > bestLength) {
                bestLength = prefix.length();
                best = e.id;
            }
        }
    }
    return best;
}

const gf::PageEntry *PageRegistry::entry(const QString &pageId) const
{
    const auto it = m_index.constFind(pageId);
    if (it == m_index.constEnd())
        return nullptr;
    return &m_model->entries()[static_cast<size_t>(*it)];
}

bool PageRegistry::contains(const QString &pageId) const
{
    return m_index.contains(pageId);
}

QVariantMap PageRegistry::page(const QString &pageId) const
{
    const gf::PageEntry *e = entry(pageId);
    if (!e)
        return {};

    return QVariantMap{
        { "id",         e->id },
        { "categoryId", e->categoryId },
        { "title",      e->title },
        { "subtitle",   e->subtitle },
        { "icon",       e->icon },
        { "component",  e->component },
        { "keywords",   e->keywords },
        { "phase",      e->phase },
        { "isCategory", e->isCategory },
        { "enabled",    e->enabled },
    };
}

QString PageRegistry::firstChildOf(const QString &categoryId) const
{
    for (const gf::PageEntry &e : m_model->entries()) {
        if (!e.isCategory && e.categoryId == categoryId)
            return e.id;
    }
    return categoryId;
}
