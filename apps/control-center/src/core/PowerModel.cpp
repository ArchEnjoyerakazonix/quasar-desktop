#include "PowerModel.h"
#include "HyprlockConfigModel.h"
#include "SettingsStore.h"

#include <QVector>
#include <QFile>
#include <QDir>
#include <QTextStream>
#include <QDebug>
#include <QStandardPaths>

namespace gf {

PowerModel::PowerModel(QObject *parent)
    : QObject(parent)
{
    // Load persisted settings
    auto *store = SettingsStore::instance();
    if (store) {
        if (store->value(QStringLiteral("system.power.screenOffIndex")).isValid())
            m_screenOffTimeoutIndex = store->value(QStringLiteral("system.power.screenOffIndex")).toInt();
        if (store->value(QStringLiteral("system.power.sleepIndex")).isValid())
            m_sleepTimeoutIndex = store->value(QStringLiteral("system.power.sleepIndex")).toInt();
        if (store->value(QStringLiteral("system.power.lidActionIndex")).isValid())
            m_lidActionIndex = store->value(QStringLiteral("system.power.lidActionIndex")).toInt();
        if (store->value(QStringLiteral("system.power.chargeLimit")).isValid())
            m_chargeLimit = store->value(QStringLiteral("system.power.chargeLimit")).toInt();
    }

    connect(&m_pollTimer, &QTimer::timeout, this, &PowerModel::refresh);
    m_pollTimer.start(3000); // Poll every 3s
    refresh();
}

static QString readSysfs(const QString &path) {
    QFile file(path);
    if (file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        QTextStream in(&file);
        return in.readAll().trimmed();
    }
    return QString();
}

void PowerModel::parseSysfsBattery()
{
    QString batDir = QStringLiteral("/sys/class/power_supply/BAT0");
    if (!QDir(batDir).exists()) {
        batDir = QStringLiteral("/sys/class/power_supply/BAT1");
        if (!QDir(batDir).exists()) {
            m_hasBattery = false;
            return;
        }
    }
    m_hasBattery = true;

    // Capacity & Status
    QString capStr = readSysfs(batDir + "/capacity");
    if (!capStr.isEmpty()) m_batteryPercentage = capStr.toInt();

    QString statusStr = readSysfs(batDir + "/status").toLower();
    if (!statusStr.isEmpty()) m_batteryState = statusStr;

    // Voltage (in V)
    double voltageV = readSysfs(batDir + "/voltage_now").toDouble() / 1000000.0;
    if (voltageV > 0.1) {
        m_voltageV = voltageV;
    } else {
        double minVolt = readSysfs(batDir + "/voltage_min_design").toDouble() / 1000000.0;
        if (minVolt > 0.1) m_voltageV = minVolt;
    }

    // Energy metrics (Wh)
    double energyNow = readSysfs(batDir + "/energy_now").toDouble() / 1000000.0;
    double energyFull = readSysfs(batDir + "/energy_full").toDouble() / 1000000.0;
    double energyDesign = readSysfs(batDir + "/energy_full_design").toDouble() / 1000000.0;
    double powerNow = readSysfs(batDir + "/power_now").toDouble() / 1000000.0;

    // Fallback to charge_* (µAh) if energy_* is absent on some vendor drivers
    if (energyFull <= 0.001) {
        double chargeNow = readSysfs(batDir + "/charge_now").toDouble() / 1000000.0;
        double chargeFull = readSysfs(batDir + "/charge_full").toDouble() / 1000000.0;
        double chargeDesign = readSysfs(batDir + "/charge_full_design").toDouble() / 1000000.0;
        double currentNow = readSysfs(batDir + "/current_now").toDouble() / 1000000.0;

        double v = m_voltageV > 1.0 ? m_voltageV : 12.0;
        energyNow = chargeNow * v;
        energyFull = chargeFull * v;
        energyDesign = chargeDesign * v;
        if (powerNow <= 0.001 && currentNow > 0.0) {
            powerNow = currentNow * v;
        }
    }

    int cycles = readSysfs(batDir + "/cycle_count").toInt();

    if (energyFull > 0.05) m_energyFullWh = energyFull;
    if (energyDesign > 0.05) {
        m_energyDesignWh = energyDesign;
        if (m_energyFullWh > 0.05) {
            m_healthPercentage = qBound(1, static_cast<int>((m_energyFullWh / m_energyDesignWh) * 100.0), 100);
        }
    }
    if (powerNow > 0.01) m_energyRateW = powerNow;
    if (cycles > 0) m_cycleCount = cycles;

    QString tech = readSysfs(batDir + "/technology");
    if (!tech.isEmpty()) m_technology = tech;

    QString mfg = readSysfs(batDir + "/manufacturer");
    if (!mfg.isEmpty()) m_vendor = mfg;

    QString mdl = readSysfs(batDir + "/model_name");
    if (!mdl.isEmpty()) m_model = mdl;

    // Estimate time remaining
    if (m_batteryState == "discharging") {
        if (powerNow > 0.5 && energyNow > 0.0) {
            double hours = energyNow / powerNow;
            int h = static_cast<int>(hours);
            int m = static_cast<int>((hours - h) * 60.0);
            if (h > 0) {
                m_timeRemaining = QStringLiteral("Estimated remaining: %1 hr %2 min").arg(h).arg(m);
            } else {
                m_timeRemaining = QStringLiteral("Estimated remaining: %1 minutes").arg(m);
            }
        } else {
            m_timeRemaining = QStringLiteral("On Battery");
        }
    } else if (m_batteryState == "charging") {
        if (powerNow > 0.5 && energyFull > energyNow) {
            double hours = (energyFull - energyNow) / powerNow;
            int h = static_cast<int>(hours);
            int m = static_cast<int>((hours - h) * 60.0);
            if (h > 0) {
                m_timeRemaining = QStringLiteral("Charging: %1 hr %2 min until full").arg(h).arg(m);
            } else {
                m_timeRemaining = QStringLiteral("Charging: %1 min until full").arg(m);
            }
        } else {
            m_timeRemaining = QStringLiteral("Charging connected");
        }
    } else if (m_batteryState == "full") {
        m_timeRemaining = QStringLiteral("Fully charged");
    } else {
        m_timeRemaining = QStringLiteral("Power connected");
    }

    // Charge limit threshold
    QString thresholdStr = readSysfs(batDir + "/charge_control_end_threshold");
    if (!thresholdStr.isEmpty()) {
        int th = thresholdStr.toInt();
        if (th > 0 && th != m_chargeLimit) {
            m_chargeLimit = th;
            emit chargeLimitChanged();
        }
    }
}

void PowerModel::parsePowerProfile()
{
    QProcess *process = new QProcess(this);
    connect(process, &QProcess::finished, this, [this, process](int exitCode, QProcess::ExitStatus status) {
        if (status == QProcess::NormalExit && exitCode == 0) {
            QString out = QString::fromUtf8(process->readAllStandardOutput()).trimmed();
            if (!out.isEmpty() && m_activeProfile != out) {
                m_activeProfile = out;
                emit profileChanged();
            }
        }
        process->deleteLater();
    });
    process->start("powerprofilesctl", {"get"});
}

void PowerModel::setActiveProfile(const QString &profile)
{
    if (m_activeProfile == profile) return;
    
    QProcess::startDetached("powerprofilesctl", {"set", profile});
    m_activeProfile = profile;
    emit profileChanged();

    auto *store = SettingsStore::instance();
    if (store) {
        store->setValue(QStringLiteral("system.power.profile"), profile);
        store->flush();
    }
}

void PowerModel::setChargeLimit(int limit)
{
    if (m_chargeLimit == limit) return;
    m_chargeLimit = limit;
    emit chargeLimitChanged();
    
    // 1. Try kernel charge threshold directly
    QString batDir = QStringLiteral("/sys/class/power_supply/BAT0");
    if (!QDir(batDir).exists()) batDir = QStringLiteral("/sys/class/power_supply/BAT1");
    QString thresholdFile = batDir + QStringLiteral("/charge_control_end_threshold");
    QFile f(thresholdFile);
    if (f.open(QIODevice::WriteOnly | QIODevice::Text)) {
        QTextStream out(&f);
        out << limit << "\n";
        f.close();
    }

    // 2. Apply via asusctl daemon if available
    QProcess::startDetached("asusctl", {"battery", "limit", QString::number(limit)});

    // 3. Persist setting
    auto *store = SettingsStore::instance();
    if (store) {
        store->setValue(QStringLiteral("system.power.chargeLimit"), limit);
        store->flush();
    }
}

void PowerModel::setScreenOffTimeoutIndex(int idx)
{
    if (m_screenOffTimeoutIndex != idx) {
        m_screenOffTimeoutIndex = idx;
        emit screenSleepChanged();
        syncScreenSleepSettings();
    }
}

void PowerModel::setSleepTimeoutIndex(int idx)
{
    if (m_sleepTimeoutIndex != idx) {
        m_sleepTimeoutIndex = idx;
        emit screenSleepChanged();
        syncScreenSleepSettings();
    }
}

void PowerModel::setLidActionIndex(int idx)
{
    if (m_lidActionIndex != idx) {
        m_lidActionIndex = idx;
        emit screenSleepChanged();
        syncScreenSleepSettings();
    }
}

int PowerModel::minutesForScreenOffIndex(int index)
{
    // The dropdown hands over a row number; hypridle wants minutes. Keeping
    // only the index is why both timeouts were remembered and never applied.
    // The last row is "Never" -> 0, which drops the listener entirely.
    static const QVector<int> kMinutes = { 2, 5, 10, 15, 30, 0 };
    return kMinutes.value(index, 0);
}

int PowerModel::minutesForSleepIndex(int index)
{
    static const QVector<int> kMinutes = { 5, 15, 30, 60, 120, 0 };
    return kMinutes.value(index, 0);
}

void PowerModel::syncScreenSleepSettings()
{
    auto *store = SettingsStore::instance();
    if (!store)
        return;

    const int screenOff = minutesForScreenOffIndex(m_screenOffTimeoutIndex);
    const int sleep = minutesForSleepIndex(m_sleepTimeoutIndex);

    store->setValue(QStringLiteral("system.power.screenOffIndex"), m_screenOffTimeoutIndex);
    store->setValue(QStringLiteral("system.power.sleepIndex"), m_sleepTimeoutIndex);
    store->setValue(QStringLiteral("system.power.lidActionIndex"), m_lidActionIndex);
    store->setValue(QStringLiteral("system.power.screenOffMinutes"), screenOff);
    store->setValue(QStringLiteral("system.power.suspendMinutes"), sleep);
    store->flush();

    HyprlockConfigModel::regenerateIdleConfig();
}

void PowerModel::refresh()
{
    parseSysfsBattery();
    parsePowerProfile();
    emit batteryChanged();
}

} // namespace gf
