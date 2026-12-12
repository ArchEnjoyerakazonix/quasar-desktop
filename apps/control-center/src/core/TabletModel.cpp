#include "TabletModel.h"
#include "HyprlandRuntime.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLoggingCategory>
#include <QProcess>

Q_LOGGING_CATEGORY(lcTablet, "quasar.tablet")

namespace gf {

static TabletModel *s_tabletInstance = nullptr;

TabletModel::TabletModel(QObject *parent)
    : QObject(parent)
{
    s_tabletInstance = this;
    probeDevices();
}

TabletModel *TabletModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

TabletModel *TabletModel::global()
{
    if (!s_tabletInstance)
        s_tabletInstance = new TabletModel();
    return s_tabletInstance;
}

void TabletModel::probeDevices()
{
    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc](int exitCode, QProcess::ExitStatus) {
        if (exitCode == 0) {
            const QByteArray data = proc->readAllStandardOutput();
            const QJsonDocument doc = QJsonDocument::fromJson(data);
            if (doc.isObject()) {
                const QJsonArray tablets = doc.object().value(QStringLiteral("tablets")).toArray();
                if (!tablets.isEmpty()) {
                    const QJsonObject t = tablets.first().toObject();
                    m_caps.hasTablet = true;
                    m_caps.name = t.value(QStringLiteral("name")).toString();
                    m_caps.supportsOutputMapping = true;
                    m_caps.supportsPressure = true;
                    m_caps.supportsButtons = true;
                } else {
                    m_caps.hasTablet = false;
                    m_caps.name.clear();
                }
                emit tabletChanged();
            }
        }
        proc->deleteLater();
    });
    proc->start(QStringLiteral("hyprctl"), {QStringLiteral("devices"), QStringLiteral("-j")});

    // Probe monitors
    QProcess *monProc = new QProcess(this);
    connect(monProc, &QProcess::finished, this, [this, monProc](int exitCode, QProcess::ExitStatus) {
        if (exitCode == 0) {
            const QByteArray data = monProc->readAllStandardOutput();
            const QJsonDocument doc = QJsonDocument::fromJson(data);
            if (doc.isArray()) {
                QVariantList outList;
                for (const QJsonValue &v : doc.array()) {
                    if (v.isObject()) {
                        outList.append(v.toObject().value(QStringLiteral("name")).toString());
                    }
                }
                m_availableOutputs = outList;
                emit availableOutputsChanged();
            }
        }
        monProc->deleteLater();
    });
    monProc->start(QStringLiteral("hyprctl"), {QStringLiteral("monitors"), QStringLiteral("-j")});
}

void TabletModel::refresh()
{
    probeDevices();
}

void TabletModel::setMappedOutput(const QString &out)
{
    if (m_mappedOutput == out)
        return;

    const QString previous = m_mappedOutput;
    m_mappedOutput = out;
    emit mappedOutputChanged();

    if (!m_caps.hasTablet)
        return;

    // Per-device options are addressed by device name; a bare `device:output`
    // has no target and is silently ignored by the compositor.
    HyprlandRuntime::applyDeviceOption(this, m_caps.name, QStringLiteral("output"), out,
                                       [this, previous] {
                                           m_mappedOutput = previous;
                                           emit mappedOutputChanged();
                                       });
}

void TabletModel::setLeftHanded(bool left)
{
    if (m_leftHanded == left)
        return;

    m_leftHanded = left;
    emit leftHandedChanged();

    if (!m_caps.hasTablet)
        return;

    HyprlandRuntime::applyDeviceOption(this, m_caps.name, QStringLiteral("left_handed"), left,
                                       [this, left] {
                                           m_leftHanded = !left;
                                           emit leftHandedChanged();
                                       });
}

} // namespace gf
