#include "DateTimeModel.h"
#include <QProcess>
#include <QDBusInterface>
#include <QDBusReply>
#include <QFile>
#include <QDir>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QDebug>
#include <algorithm>

namespace gf {

DateTimeModel::DateTimeModel(QObject *parent)
    : QObject(parent)
{
    m_languageNames = {
        "English (United States) [en_US.UTF-8]",
        "Русский (Russian) [ru_RU.UTF-8]",
        "中文 (Simplified Chinese) [zh_CN.UTF-8]"
    };

    m_languageCodes = {
        "en_US.UTF-8",
        "ru_RU.UTF-8",
        "zh_CN.UTF-8"
    };

    loadSettings();
    loadFromTimedatectl();
    loadFromLocalectl();
    loadAvailableTimezones();

    connect(&m_tickTimer, &QTimer::timeout, this, &DateTimeModel::timeChanged);
    m_tickTimer.start(1000);
}

void DateTimeModel::loadAvailableTimezones() {
    QStringList zones;
    QProcess proc;
    proc.start("timedatectl", {"list-timezones"});
    if (proc.waitForFinished(2000)) {
        QString out = QString::fromUtf8(proc.readAllStandardOutput());
        zones = out.split('\n', Qt::SkipEmptyParts);
    }

    if (zones.isEmpty()) {
        zones = {
            "Africa/Cairo", "Africa/Johannesburg", "Africa/Lagos", "Africa/Nairobi",
            "America/Anchorage", "America/Argentina/Buenos_Aires", "America/Bogota", "America/Chicago",
            "America/Denver", "America/Los_Angeles", "America/Mexico_City", "America/New_York",
            "America/Phoenix", "America/Santiago", "America/Sao_Paulo", "America/Toronto", "America/Vancouver",
            "Asia/Almaty", "Asia/Bangkok", "Asia/Dubai", "Asia/Hong_Kong", "Asia/Istanbul", "Asia/Jakarta",
            "Asia/Jerusalem", "Asia/Kolkata", "Asia/Seoul", "Asia/Shanghai", "Asia/Singapore",
            "Asia/Tashkent", "Asia/Tbilisi", "Asia/Tehran", "Asia/Tokyo", "Asia/Yerevan",
            "Atlantic/Reykjavik", "Australia/Adelaide", "Australia/Brisbane", "Australia/Melbourne",
            "Australia/Perth", "Australia/Sydney", "Europe/Amsterdam", "Europe/Athens", "Europe/Belgrade",
            "Europe/Berlin", "Europe/Brussels", "Europe/Bucharest", "Europe/Budapest", "Europe/Copenhagen",
            "Europe/Dublin", "Europe/Helsinki", "Europe/Kyiv", "Europe/Lisbon", "Europe/London",
            "Europe/Madrid", "Europe/Minsk", "Europe/Moscow", "Europe/Oslo", "Europe/Paris",
            "Europe/Prague", "Europe/Rome", "Europe/Stockholm", "Europe/Vienna", "Europe/Warsaw",
            "Europe/Zurich", "Pacific/Auckland", "Pacific/Honolulu", "UTC"
        };
    }

    if (!m_timezone.isEmpty() && !zones.contains(m_timezone)) {
        zones.prepend(m_timezone);
    }

    std::sort(zones.begin(), zones.end());
    m_availableTimezones = zones;
    emit timezoneListChanged();
}

int DateTimeModel::timezoneIndex() const {
    if (m_availableTimezones.isEmpty()) return 0;
    int idx = m_availableTimezones.indexOf(m_timezone);
    return idx >= 0 ? idx : 0;
}

int DateTimeModel::languageIndex() const {
    int idx = m_languageCodes.indexOf(m_currentLanguage);
    return idx >= 0 ? idx : 0;
}

QString DateTimeModel::currentTimeStr() const {
    QDateTime now = QDateTime::currentDateTime();
    if (m_use24HourFormat) {
        return m_showSeconds ? now.toString("HH:mm:ss") : now.toString("HH:mm");
    } else {
        return m_showSeconds ? now.toString("hh:mm:ss AP") : now.toString("hh:mm AP");
    }
}

QString DateTimeModel::currentDateStr() const {
    QDateTime now = QDateTime::currentDateTime();
    QString dFmt;
    switch (m_dateFormatIndex) {
        case 1: dFmt = "yyyy-MM-dd"; break;
        case 2: dFmt = "MM/dd/yyyy"; break;
        default: dFmt = "dd.MM.yyyy"; break;
    }
    return QString("%1 · %2").arg(now.toString("dddd")).arg(now.toString(dFmt));
}

void DateTimeModel::setNtpEnabled(bool enabled) {
    if (m_ntpEnabled == enabled) return;
    m_ntpEnabled = enabled;

    QProcess::startDetached("timedatectl", {"set-ntp", enabled ? "true" : "false"});
    emit ntpChanged();
}

void DateTimeModel::setTimezone(const QString &tz) {
    if (m_timezone == tz || tz.isEmpty()) return;
    m_timezone = tz;

    QProcess::execute("timedatectl", {"set-timezone", tz});
    emit timezoneChanged();
    emit timeChanged();
}

void DateTimeModel::setTimezoneByIndex(int index) {
    if (index >= 0 && index < m_availableTimezones.size()) {
        setTimezone(m_availableTimezones.at(index));
    }
}

void DateTimeModel::setUse24HourFormat(bool use24) {
    if (m_use24HourFormat == use24) return;
    m_use24HourFormat = use24;
    saveSettings();
    emit formatChanged();
    emit timeChanged();
}

void DateTimeModel::setShowSeconds(bool show) {
    if (m_showSeconds == show) return;
    m_showSeconds = show;
    saveSettings();
    emit formatChanged();
    emit timeChanged();
}

void DateTimeModel::setFirstDayOfWeek(int day) {
    if (m_firstDayOfWeek == day) return;
    m_firstDayOfWeek = day;
    saveSettings();
    emit formatChanged();
}

void DateTimeModel::setDateFormatIndex(int idx) {
    if (m_dateFormatIndex == idx) return;
    m_dateFormatIndex = idx;
    saveSettings();
    emit formatChanged();
    emit timeChanged();
}

void DateTimeModel::setCurrentLanguage(const QString &lang) {
    if (m_currentLanguage == lang || lang.isEmpty()) return;
    m_currentLanguage = lang;

    QProcess::execute("localectl", {"set-locale", QString("LANG=%1").arg(lang)});
    saveSettings();
    emit languageChanged();
}

void DateTimeModel::setLanguageByIndex(int index) {
    if (index >= 0 && index < m_languageCodes.size()) {
        setCurrentLanguage(m_languageCodes.at(index));
    }
}

void DateTimeModel::setIsLocalRtc(bool local) {
    if (m_isLocalRtc == local) return;
    m_isLocalRtc = local;

    QProcess::startDetached("timedatectl", {"set-local-rtc", local ? "1" : "0"});
    emit rtcChanged();
}

void DateTimeModel::syncTimeNow() {
    QProcess::startDetached("timedatectl", {"set-ntp", "true"});
    refresh();
}

void DateTimeModel::refresh() {
    loadFromTimedatectl();
    loadFromLocalectl();
    loadAvailableTimezones();
    emit ntpChanged();
    emit timezoneChanged();
    emit languageChanged();
    emit timeChanged();
}

void DateTimeModel::loadFromTimedatectl() {
    QProcess proc;
    proc.start("timedatectl", {"status"});
    if (proc.waitForFinished(1000)) {
        QString out = QString::fromUtf8(proc.readAllStandardOutput());
        QStringList lines = out.split('\n');
        for (const QString &line : lines) {
            QString trimmed = line.trimmed();
            if (trimmed.startsWith("Time zone:")) {
                // e.g. "Time zone: Asia/Yerevan (+04, +0400)"
                QStringList parts = trimmed.split(':');
                if (parts.size() > 1) {
                    QString tzFull = parts[1].trimmed();
                    m_timezone = tzFull.section(' ', 0, 0);
                }
            } else if (trimmed.startsWith("NTP service:")) {
                m_ntpEnabled = trimmed.contains("active");
            } else if (trimmed.startsWith("System clock synchronized:")) {
                m_ntpSynchronized = trimmed.contains("yes");
            } else if (trimmed.startsWith("RTC in local TZ:")) {
                m_isLocalRtc = trimmed.contains("yes");
                m_rtcTimeStr = m_isLocalRtc ? "RTC: Local Timezone" : "RTC: UTC (Standard)";
            }
        }
    }
}

void DateTimeModel::loadFromLocalectl() {
    QProcess proc;
    proc.start("localectl", {"status"});
    if (proc.waitForFinished(1000)) {
        QString out = QString::fromUtf8(proc.readAllStandardOutput());
        QStringList lines = out.split('\n');
        for (const QString &line : lines) {
            QString trimmed = line.trimmed();
            if (trimmed.startsWith("System Locale:")) {
                // "System Locale: LANG=en_US.UTF-8"
                int idx = trimmed.indexOf("LANG=");
                if (idx != -1) {
                    m_currentLanguage = trimmed.mid(idx + 5).trimmed();
                }
            }
        }
    }
}

void DateTimeModel::loadSettings() {
    QString cfgPath = QDir::homePath() + "/.config/quasar/settings.json";
    QFile file(cfgPath);
    if (file.open(QIODevice::ReadOnly)) {
        QJsonDocument doc = QJsonDocument::fromJson(file.readAll());
        if (doc.isObject()) {
            QJsonObject root = doc.object();
            if (root.contains("clock24h")) m_use24HourFormat = root["clock24h"].toBool();
            if (root.contains("showSeconds")) m_showSeconds = root["showSeconds"].toBool();
            if (root.contains("firstDayOfWeek")) m_firstDayOfWeek = root["firstDayOfWeek"].toInt();
            if (root.contains("dateFormatIndex")) m_dateFormatIndex = root["dateFormatIndex"].toInt();
            if (root.contains("systemLanguage")) m_currentLanguage = root["systemLanguage"].toString();
        }
    }
}

void DateTimeModel::saveSettings() {
    QString cfgDir = QDir::homePath() + "/.config/quasar";
    QDir().mkpath(cfgDir);
    QString cfgPath = cfgDir + "/settings.json";

    QJsonObject root;
    QFile file(cfgPath);
    if (file.open(QIODevice::ReadOnly)) {
        QJsonDocument doc = QJsonDocument::fromJson(file.readAll());
        if (doc.isObject()) root = doc.object();
        file.close();
    }

    root["clock24h"] = m_use24HourFormat;
    root["showSeconds"] = m_showSeconds;
    root["firstDayOfWeek"] = m_firstDayOfWeek;
    root["dateFormatIndex"] = m_dateFormatIndex;
    root["systemLanguage"] = m_currentLanguage;

    if (file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        file.write(QJsonDocument(root).toJson(QJsonDocument::Indented));
    }
}

} // namespace gf
