#pragma once

#include <QHash>
#include <QObject>
#include <QQmlEngine>
#include <QVariantMap>

#include "PageModel.h"

class PageRegistry : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Pages)
    QML_SINGLETON

    Q_PROPERTY(PageModel *model READ model CONSTANT)

public:
    explicit PageRegistry(QObject *parent = nullptr);

    /// The instance the QML engine created, or one made on demand -- so the
    /// navigation manifest is reachable from plain C++ and from tests.
    static PageRegistry *global();

    PageModel *model() const { return m_model; }

    Q_INVOKABLE QVariantMap page(const QString &pageId) const;
    Q_INVOKABLE bool contains(const QString &pageId) const;
    Q_INVOKABLE QString firstChildOf(const QString &categoryId) const;

    /// The page that owns \a key, from the `settings` prefixes in pages.json.
    Q_INVOKABLE QString pageForSetting(const QString &key) const;

    const gf::PageEntry *entry(const QString &pageId) const;

private:
    void loadManifest(const QString &path);

    PageModel *m_model = nullptr;
    QHash<QString, int> m_index;   // pageId -> row
};
