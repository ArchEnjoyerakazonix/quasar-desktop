#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QStringList>
#include <QTimer>
#include <QVariantList>

class PageRegistry;

class NavigationController : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Nav)
    QML_SINGLETON

    Q_PROPERTY(QString currentPageId READ currentPageId NOTIFY currentChanged)
    Q_PROPERTY(QString currentCategoryId READ currentCategoryId NOTIFY currentChanged)
    Q_PROPERTY(QVariantList breadcrumb READ breadcrumb NOTIFY currentChanged)
    Q_PROPERTY(bool canGoBack READ canGoBack NOTIFY historyChanged)
    Q_PROPERTY(bool canGoForward READ canGoForward NOTIFY historyChanged)
    Q_PROPERTY(QString highlightKey READ highlightKey NOTIFY highlightChanged)
    Q_PROPERTY(QVariantList recentPages READ recentPages NOTIFY historyChanged)

public:
    /// Resolves the Pages singleton from the same engine, so the controller
    /// never has to be wired up manually in main().
    static NavigationController *create(QQmlEngine *engine, QJSEngine *);

    QString currentPageId() const;
    QString currentCategoryId() const;
    QVariantList breadcrumb() const;
    bool canGoBack() const { return m_index > 0; }
    bool canGoForward() const { return m_index >= 0 && m_index < m_history.size() - 1; }

    /// The last few distinct pages visited, newest first, for the home page.
    QVariantList recentPages() const;
    QString highlightKey() const { return m_highlightKey; }

    Q_INVOKABLE void navigate(const QString &pageId, const QString &highlight = QString());
    Q_INVOKABLE void back();
    Q_INVOKABLE void forward();
    Q_INVOKABLE bool openDeepLink(const QString &link);

signals:
    void currentChanged();
    void historyChanged();
    void highlightChanged();
    void navigated(const QString &pageId);

private:
    explicit NavigationController(PageRegistry *registry, QObject *parent = nullptr);
    void goTo(int index);

    PageRegistry *m_registry = nullptr;
    QStringList m_history;
    int m_index = -1;
    QString m_highlightKey;
    QTimer m_highlightTimer;
};
