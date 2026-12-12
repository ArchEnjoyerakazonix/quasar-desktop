#include "DefaultAppsModel.h"

#include <QDir>
#include <QFile>
#include <QLoggingCategory>
#include <QProcess>
#include <QSettings>

Q_LOGGING_CATEGORY(lcDefaults, "quasar.defaults")

namespace gf {

static DefaultAppsModel *s_defInstance = nullptr;

DefaultAppsModel::DefaultAppsModel(QObject *parent)
    : QObject(parent)
{
    s_defInstance = this;
    queryAssociations();
}

DefaultAppsModel *DefaultAppsModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

DefaultAppsModel *DefaultAppsModel::global()
{
    if (!s_defInstance)
        s_defInstance = new DefaultAppsModel();
    return s_defInstance;
}

void DefaultAppsModel::queryAssociations()
{
    struct CatDef {
        const char *id;
        const char *name;
        const char *mime;
        const char *icon;
    };

    static const CatDef kDefs[] = {
        {"browser", "Web Browser", "x-scheme-handler/https", "globe"},
        {"filemanager", "File Manager", "inode/directory", "folder"},
        {"editor", "Text Editor", "text/plain", "file-text"},
        {"mail", "Mail Client", "x-scheme-handler/mailto", "mail"},
        {"terminal", "Terminal Emulator", "", "terminal"}
    };

    QVariantList cats;

    for (const auto &d : kDefs) {
        QVariantMap cat;
        cat[QStringLiteral("id")] = QString::fromLatin1(d.id);
        cat[QStringLiteral("name")] = QString::fromLatin1(d.name);
        cat[QStringLiteral("mime")] = QString::fromLatin1(d.mime);
        cat[QStringLiteral("icon")] = QString::fromLatin1(d.icon);

        QString currentDesktop;
        if (qstrlen(d.mime) > 0) {
            QProcess p;
            p.start(QStringLiteral("xdg-mime"), {QStringLiteral("query"), QStringLiteral("default"), QString::fromLatin1(d.mime)});
            p.waitForFinished(800);
            currentDesktop = QString::fromUtf8(p.readAllStandardOutput()).trimmed();
        } else {
            // Terminal fallback: check Kitty, Alacritty, Foot
            currentDesktop = QStringLiteral("kitty.desktop");
        }

        cat[QStringLiteral("currentApp")] = currentDesktop;

        // Build list of popular apps for this category
        QVariantList available;
        if (QLatin1String(d.id) == QLatin1String("browser")) {
            available.append(QVariantMap{{QStringLiteral("desktop"), QStringLiteral("vivaldi-stable.desktop")}, {QStringLiteral("name"), QStringLiteral("Vivaldi")}});
            available.append(QVariantMap{{QStringLiteral("desktop"), QStringLiteral("zen.desktop")}, {QStringLiteral("name"), QStringLiteral("Zen Browser")}});
            available.append(QVariantMap{{QStringLiteral("desktop"), QStringLiteral("google-chrome.desktop")}, {QStringLiteral("name"), QStringLiteral("Google Chrome")}});
            available.append(QVariantMap{{QStringLiteral("desktop"), QStringLiteral("firefox.desktop")}, {QStringLiteral("name"), QStringLiteral("Firefox")}});
            m_defaultBrowser = currentDesktop;
        } else if (QLatin1String(d.id) == QLatin1String("filemanager")) {
            available.append(QVariantMap{{QStringLiteral("desktop"), QStringLiteral("org.kde.dolphin.desktop")}, {QStringLiteral("name"), QStringLiteral("Dolphin")}});
            available.append(QVariantMap{{QStringLiteral("desktop"), QStringLiteral("nemo.desktop")}, {QStringLiteral("name"), QStringLiteral("Nemo")}});
            available.append(QVariantMap{{QStringLiteral("desktop"), QStringLiteral("thunar.desktop")}, {QStringLiteral("name"), QStringLiteral("Thunar")}});
            available.append(QVariantMap{{QStringLiteral("desktop"), QStringLiteral("codium.desktop")}, {QStringLiteral("name"), QStringLiteral("VSCodium")}});
            m_defaultFileManager = currentDesktop;
        } else if (QLatin1String(d.id) == QLatin1String("editor")) {
            available.append(QVariantMap{{QStringLiteral("desktop"), QStringLiteral("codium.desktop")}, {QStringLiteral("name"), QStringLiteral("VSCodium")}});
            available.append(QVariantMap{{QStringLiteral("desktop"), QStringLiteral("org.kde.kate.desktop")}, {QStringLiteral("name"), QStringLiteral("Kate")}});
            available.append(QVariantMap{{QStringLiteral("desktop"), QStringLiteral("nvim.desktop")}, {QStringLiteral("name"), QStringLiteral("Neovim")}});
            m_defaultEditor = currentDesktop;
        } else if (QLatin1String(d.id) == QLatin1String("terminal")) {
            available.append(QVariantMap{{QStringLiteral("desktop"), QStringLiteral("kitty.desktop")}, {QStringLiteral("name"), QStringLiteral("Kitty")}});
            available.append(QVariantMap{{QStringLiteral("desktop"), QStringLiteral("alacritty.desktop")}, {QStringLiteral("name"), QStringLiteral("Alacritty")}});
            available.append(QVariantMap{{QStringLiteral("desktop"), QStringLiteral("foot.desktop")}, {QStringLiteral("name"), QStringLiteral("Foot")}});
            m_defaultTerminal = currentDesktop;
        } else {
            available.append(QVariantMap{{QStringLiteral("desktop"), currentDesktop}, {QStringLiteral("name"), currentDesktop}});
        }

        cat[QStringLiteral("availableApps")] = available;
        cats.append(cat);
    }

    m_categories = cats;
    emit categoriesChanged();
}

void DefaultAppsModel::refresh()
{
    queryAssociations();
}

void DefaultAppsModel::setDefaultApp(const QString &categoryId, const QString &desktopFile)
{
    QString mime;
    if (categoryId == QLatin1String("browser")) mime = QStringLiteral("x-scheme-handler/https");
    else if (categoryId == QLatin1String("filemanager")) mime = QStringLiteral("inode/directory");
    else if (categoryId == QLatin1String("editor")) mime = QStringLiteral("text/plain");
    else if (categoryId == QLatin1String("mail")) mime = QStringLiteral("x-scheme-handler/mailto");

    if (!mime.isEmpty()) {
        QProcess *proc = new QProcess(this);
        connect(proc, &QProcess::finished, this, [this, proc](int exitCode, QProcess::ExitStatus) {
            const bool ok = (exitCode == 0);
            emit operationFinished(ok, ok ? QStringLiteral("Default application updated") : QStringLiteral("Failed to set default app"));
            queryAssociations();
            proc->deleteLater();
        });
        proc->start(QStringLiteral("xdg-mime"), {QStringLiteral("default"), desktopFile, mime});
    }
}

} // namespace gf
