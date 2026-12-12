#include "KeyboardModel.h"
#include "HyprlandRuntime.h"
#include "SettingsStore.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLoggingCategory>
#include <QProcess>
#include <QRegularExpression>

Q_LOGGING_CATEGORY(lcKbd, "quasar.keyboard")

namespace gf {

static KeyboardModel *s_kbdInstance = nullptr;

KeyboardModel::KeyboardModel(QObject *parent)
    : QObject(parent)
    , m_store(SettingsStore::instance())
{
    s_kbdInstance = this;
    loadCatalog();
    queryHyprlandState();
}

KeyboardModel *KeyboardModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

KeyboardModel *KeyboardModel::global()
{
    if (!s_kbdInstance)
        s_kbdInstance = new KeyboardModel();
    return s_kbdInstance;
}

void KeyboardModel::loadCatalog()
{
    // High-quality catalog of standard XKB layouts
    struct CatItem { const char *code; const char *name; };
    static const CatItem kCatalog[] = {
        {"us", "English (US)"},
        {"ru", "Russian"},
        {"custom_ru", "Russian (Custom/Typewriter)"},
        {"de", "German"},
        {"fr", "French"},
        {"es", "Spanish"},
        {"it", "Italian"},
        {"pt", "Portuguese"},
        {"tr", "Turkish"},
        {"pl", "Polish"},
        {"ua", "Ukrainian"},
        {"by", "Belarusian"},
        {"kz", "Kazakh"},
        {"jp", "Japanese"},
        {"kr", "Korean"},
        {"cn", "Chinese"},
        {"se", "Swedish"},
        {"no", "Norwegian"},
        {"fi", "Finnish"},
        {"cz", "Czech"}
    };

    QVariantList list;
    for (const auto &item : kCatalog) {
        QVariantMap m;
        m[QStringLiteral("code")] = QString::fromLatin1(item.code);
        m[QStringLiteral("name")] = QString::fromLatin1(item.name);
        list.append(m);
    }
    m_catalogLayouts = list;
}

void KeyboardModel::queryHyprlandState()
{
    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc](int exitCode, QProcess::ExitStatus) {
        if (exitCode == 0) {
            const QByteArray data = proc->readAllStandardOutput();
            const QJsonDocument doc = QJsonDocument::fromJson(data);
            if (doc.isObject()) {
                const QString str = doc.object().value(QStringLiteral("str")).toString();
                if (!str.isEmpty()) {
                    m_activeLayoutsString = str;
                    const QStringList parts = str.split(QLatin1Char(','), Qt::SkipEmptyParts);
                    QVariantList activeList;
                    for (const QString &code : parts) {
                        const QString trimmed = code.trimmed();
                        QString name = trimmed;
                        for (const QVariant &cat : m_catalogLayouts) {
                            if (cat.toMap().value(QStringLiteral("code")).toString() == trimmed) {
                                name = cat.toMap().value(QStringLiteral("name")).toString();
                                break;
                            }
                        }
                        QVariantMap item;
                        item[QStringLiteral("code")] = trimmed;
                        item[QStringLiteral("name")] = name;
                        activeList.append(item);
                    }
                    m_activeLayouts = activeList;
                    emit layoutsChanged();
                }
            }
        }
        proc->deleteLater();
    });
    proc->start(QStringLiteral("hyprctl"), {QStringLiteral("getoption"), QStringLiteral("input:kb_layout"), QStringLiteral("-j")});

    // Query switch options
    QProcess *optProc = new QProcess(this);
    connect(optProc, &QProcess::finished, this, [this, optProc](int exitCode, QProcess::ExitStatus) {
        if (exitCode == 0) {
            const QByteArray data = optProc->readAllStandardOutput();
            const QJsonDocument doc = QJsonDocument::fromJson(data);
            if (doc.isObject()) {
                const QString str = doc.object().value(QStringLiteral("str")).toString().trimmed();
                if (!str.isEmpty()) {
                    m_switchOption = str;
                    emit switchOptionChanged();
                }
            }
        }
        optProc->deleteLater();
    });
    optProc->start(QStringLiteral("hyprctl"), {QStringLiteral("getoption"), QStringLiteral("input:kb_options"), QStringLiteral("-j")});
}

void KeyboardModel::refresh()
{
    queryHyprlandState();
}

void KeyboardModel::addLayout(const QString &code)
{
    for (const QVariant &v : m_activeLayouts) {
        if (v.toMap().value(QStringLiteral("code")).toString() == code)
            return; // Already present
    }

    QString name = code;
    for (const QVariant &cat : m_catalogLayouts) {
        if (cat.toMap().value(QStringLiteral("code")).toString() == code) {
            name = cat.toMap().value(QStringLiteral("name")).toString();
            break;
        }
    }

    QVariantMap item;
    item[QStringLiteral("code")] = code;
    item[QStringLiteral("name")] = name;
    m_activeLayouts.append(item);

    QStringList codes;
    for (const QVariant &v : m_activeLayouts) {
        codes.append(v.toMap().value(QStringLiteral("code")).toString());
    }
    m_activeLayoutsString = codes.join(QLatin1Char(','));
    emit layoutsChanged();
    applyLayoutsToCompositor();
}

void KeyboardModel::removeLayout(int index)
{
    if (index < 0 || index >= m_activeLayouts.size()) return;
    if (m_activeLayouts.size() <= 1) {
        emit operationResult(false, QStringLiteral("Cannot remove the last layout."));
        return;
    }

    m_activeLayouts.removeAt(index);
    QStringList codes;
    for (const QVariant &v : m_activeLayouts) {
        codes.append(v.toMap().value(QStringLiteral("code")).toString());
    }
    m_activeLayoutsString = codes.join(QLatin1Char(','));
    emit layoutsChanged();
    applyLayoutsToCompositor();
}

void KeyboardModel::moveLayout(int fromIndex, int toIndex)
{
    if (fromIndex < 0 || fromIndex >= m_activeLayouts.size()) return;
    if (toIndex < 0 || toIndex >= m_activeLayouts.size()) return;
    if (fromIndex == toIndex) return;

    m_activeLayouts.move(fromIndex, toIndex);
    QStringList codes;
    for (const QVariant &v : m_activeLayouts) {
        codes.append(v.toMap().value(QStringLiteral("code")).toString());
    }
    m_activeLayoutsString = codes.join(QLatin1Char(','));
    emit layoutsChanged();
    applyLayoutsToCompositor();
}

void KeyboardModel::setSwitchOption(const QString &opt)
{
    if (m_switchOption != opt) {
        m_switchOption = opt;
        emit switchOptionChanged();
        applyOptionToCompositor();
    }
}

void KeyboardModel::setRepeatRate(int rate)
{
    if (m_repeatRate != rate) {
        m_repeatRate = rate;
        emit repeatParamsChanged();
        applyRepeatToCompositor();
    }
}

void KeyboardModel::setRepeatDelay(int delay)
{
    if (m_repeatDelay != delay) {
        m_repeatDelay = delay;
        emit repeatParamsChanged();
        applyRepeatToCompositor();
    }
}

void KeyboardModel::setNumlockOnBoot(bool enabled)
{
    if (m_numlockOnBoot != enabled) {
        m_numlockOnBoot = enabled;
        emit numlockChanged();
        HyprlandRuntime::applyOption(this, QStringLiteral("input"),
                                     QStringLiteral("numlock_by_default"), enabled,
                                     [this, enabled] {
                                         m_numlockOnBoot = !enabled;
                                         emit numlockChanged();
                                     });
    }
}

void KeyboardModel::applyLayoutsToCompositor()
{
    HyprlandRuntime::applyOption(this, QStringLiteral("input"), QStringLiteral("kb_layout"),
                                 m_activeLayoutsString, [this] {
                                     emit operationResult(false, tr("Failed to apply layouts"));
                                 });
}

void KeyboardModel::applyOptionToCompositor()
{
    HyprlandRuntime::applyOption(this, QStringLiteral("input"), QStringLiteral("kb_options"),
                                 m_switchOption);
}

void KeyboardModel::applyRepeatToCompositor()
{
    HyprlandRuntime::applyOption(this, QStringLiteral("input"), QStringLiteral("repeat_rate"), m_repeatRate);
    HyprlandRuntime::applyOption(this, QStringLiteral("input"), QStringLiteral("repeat_delay"), m_repeatDelay);
}

} // namespace gf
