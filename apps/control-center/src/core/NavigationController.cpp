#include "NavigationController.h"
#include "PageRegistry.h"

#include <QLoggingCategory>
#include <QUrl>
#include <QUrlQuery>

Q_LOGGING_CATEGORY(lcNav, "quasar.nav")

NavigationController *NavigationController::create(QQmlEngine *engine, QJSEngine *)
{
    auto *registry = engine->singletonInstance<PageRegistry *>("Quasar.Core", "Pages");
    Q_ASSERT(registry);
    return new NavigationController(registry);
}

NavigationController::NavigationController(PageRegistry *registry, QObject *parent)
    : QObject(parent)
    , m_registry(registry)
{
    m_highlightTimer.setSingleShot(true);
    m_highlightTimer.setInterval(2500);
    connect(&m_highlightTimer, &QTimer::timeout, this, [this] {
        m_highlightKey.clear();
        emit highlightChanged();
    });

    navigate(QStringLiteral("home"));
}

QString NavigationController::currentPageId() const
{
    return (m_index >= 0 && m_index < m_history.size()) ? m_history.at(m_index) : QString();
}

QString NavigationController::currentCategoryId() const
{
    return currentPageId().section(QLatin1Char('/'), 0, 0);
}

QVariantList NavigationController::breadcrumb() const
{
    QVariantList crumbs;
    QString acc;
    const auto parts = currentPageId().split(QLatin1Char('/'), Qt::SkipEmptyParts);
    for (const QString &part : parts) {
        acc = acc.isEmpty() ? part : acc + QLatin1Char('/') + part;
        const QVariantMap meta = m_registry->page(acc);
        crumbs.append(QVariantMap{
            { "id", acc },
            { "title", meta.value(QStringLiteral("title"), acc) },
        });
    }
    return crumbs;
}

void NavigationController::navigate(const QString &pageId, const QString &highlight)
{
    QString target = pageId;
    if (!m_registry->contains(target) && target.contains(QLatin1Char('/'))) {
        target = target.section(QLatin1Char('/'), -1);
    }

    if (!m_registry->contains(target)) {
        qCWarning(lcNav) << "refusing to navigate to unknown page" << pageId;
        return;
    }

    if (!highlight.isEmpty()) {
        m_highlightKey = highlight;
        m_highlightTimer.start();
        emit highlightChanged();
    }

    if (target == currentPageId())
        return;

    // truncate the forward stack, then push
    if (m_index >= 0 && m_index < m_history.size() - 1)
        m_history.erase(m_history.begin() + m_index + 1, m_history.end());

    m_history.append(target);
    m_index = m_history.size() - 1;

    emit currentChanged();
    emit historyChanged();
    emit navigated(target);
}

QVariantList NavigationController::recentPages() const
{
    QVariantList out;
    QStringList seen;
    for (int i = m_index; i >= 0 && out.size() < 5; --i) {
        const QString id = m_history.at(i);
        if (id == currentPageId() || seen.contains(id))
            continue;
        const QVariantMap meta = m_registry->page(id);
        if (meta.isEmpty() || meta.value(QStringLiteral("isCategory")).toBool())
            continue;
        seen << id;
        out.append(meta);
    }
    return out;
}

void NavigationController::goTo(int index)
{
    if (index < 0 || index >= m_history.size() || index == m_index)
        return;
    m_index = index;
    emit currentChanged();
    emit historyChanged();
    emit navigated(currentPageId());
}

void NavigationController::back() { goTo(m_index - 1); }
void NavigationController::forward() { goTo(m_index + 1); }

bool NavigationController::openDeepLink(const QString &link)
{
    const QUrl url(link);
    if (url.scheme() != QLatin1String("quasar-settings")) {
        qCWarning(lcNav) << "unsupported deep link scheme" << url.scheme();
        return false;
    }

    QString path = url.host() + url.path();     // host carries the first segment
    while (path.endsWith(QLatin1Char('/')))
        path.chop(1);

    QString target = path;
    if (!m_registry->contains(target) && target.contains(QLatin1Char('/'))) {
        target = target.section(QLatin1Char('/'), -1);
    }

    if (target.isEmpty() || !m_registry->contains(target)) {
        qCWarning(lcNav) << "deep link points at an unknown page:" << path;
        return false;
    }

    navigate(target, QUrlQuery(url).queryItemValue(QStringLiteral("highlight")));
    return true;
}
