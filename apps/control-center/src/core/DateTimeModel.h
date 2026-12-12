#pragma once

#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QDateTime>
#include <QTimer>
#include <QtQml/qqml.h>

namespace gf {

class DateTimeModel : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QString currentTimeStr READ currentTimeStr NOTIFY timeChanged)
    Q_PROPERTY(QString currentDateStr READ currentDateStr NOTIFY timeChanged)
    Q_PROPERTY(bool ntpEnabled READ ntpEnabled WRITE setNtpEnabled NOTIFY ntpChanged)
    Q_PROPERTY(bool ntpSynchronized READ ntpSynchronized NOTIFY ntpChanged)
    
    Q_PROPERTY(QString timezone READ timezone WRITE setTimezone NOTIFY timezoneChanged)
    Q_PROPERTY(QStringList availableTimezones READ availableTimezones NOTIFY timezoneListChanged)
    Q_PROPERTY(int timezoneIndex READ timezoneIndex NOTIFY timezoneChanged)
    
    Q_PROPERTY(bool use24HourFormat READ use24HourFormat WRITE setUse24HourFormat NOTIFY formatChanged)
    Q_PROPERTY(bool showSeconds READ showSeconds WRITE setShowSeconds NOTIFY formatChanged)
    
    Q_PROPERTY(QString currentLanguage READ currentLanguage WRITE setCurrentLanguage NOTIFY languageChanged)
    Q_PROPERTY(QStringList languageNames READ languageNames CONSTANT)
    Q_PROPERTY(QStringList languageCodes READ languageCodes CONSTANT)
    Q_PROPERTY(int languageIndex READ languageIndex NOTIFY languageChanged)
    
    Q_PROPERTY(int firstDayOfWeek READ firstDayOfWeek WRITE setFirstDayOfWeek NOTIFY formatChanged)
    Q_PROPERTY(int dateFormatIndex READ dateFormatIndex WRITE setDateFormatIndex NOTIFY formatChanged)
    Q_PROPERTY(bool isLocalRtc READ isLocalRtc WRITE setIsLocalRtc NOTIFY rtcChanged)
    Q_PROPERTY(QString rtcTimeStr READ rtcTimeStr NOTIFY timeChanged)

public:
    explicit DateTimeModel(QObject *parent = nullptr);

    QString currentTimeStr() const;
    QString currentDateStr() const;
    
    bool ntpEnabled() const { return m_ntpEnabled; }
    Q_INVOKABLE void setNtpEnabled(bool enabled);

    bool ntpSynchronized() const { return m_ntpSynchronized; }

    QString timezone() const { return m_timezone; }
    Q_INVOKABLE void setTimezone(const QString &tz);
    Q_INVOKABLE void setTimezoneByIndex(int index);
    QStringList availableTimezones() const { return m_availableTimezones; }
    int timezoneIndex() const;

    bool use24HourFormat() const { return m_use24HourFormat; }
    Q_INVOKABLE void setUse24HourFormat(bool use24);

    bool showSeconds() const { return m_showSeconds; }
    Q_INVOKABLE void setShowSeconds(bool show);

    QString currentLanguage() const { return m_currentLanguage; }
    Q_INVOKABLE void setCurrentLanguage(const QString &lang);
    Q_INVOKABLE void setLanguageByIndex(int index);
    QStringList languageNames() const { return m_languageNames; }
    QStringList languageCodes() const { return m_languageCodes; }
    int languageIndex() const;

    int firstDayOfWeek() const { return m_firstDayOfWeek; }
    Q_INVOKABLE void setFirstDayOfWeek(int day);

    int dateFormatIndex() const { return m_dateFormatIndex; }
    Q_INVOKABLE void setDateFormatIndex(int idx);

    bool isLocalRtc() const { return m_isLocalRtc; }
    Q_INVOKABLE void setIsLocalRtc(bool local);

    QString rtcTimeStr() const { return m_rtcTimeStr; }

    Q_INVOKABLE void syncTimeNow();
    Q_INVOKABLE void refresh();

signals:
    void timeChanged();
    void ntpChanged();
    void timezoneChanged();
    void timezoneListChanged();
    void formatChanged();
    void languageChanged();
    void rtcChanged();

private:
    void loadFromTimedatectl();
    void loadFromLocalectl();
    void loadAvailableTimezones();
    void loadSettings();
    void saveSettings();

    QTimer m_tickTimer;
    bool m_ntpEnabled{true};
    bool m_ntpSynchronized{true};
    QString m_timezone{"Asia/Yerevan"};
    QStringList m_availableTimezones;

    bool m_use24HourFormat{true};
    bool m_showSeconds{false};
    int m_firstDayOfWeek{0}; // 0=Monday, 1=Sunday, 2=Saturday
    int m_dateFormatIndex{0}; // 0=DD.MM.YYYY, 1=YYYY-MM-DD, 2=MM/DD/YYYY

    QString m_currentLanguage{"en_US.UTF-8"};
    QStringList m_languageNames;
    QStringList m_languageCodes;

    bool m_isLocalRtc{false};
    QString m_rtcTimeStr{"RTC: UTC"};
};

} // namespace gf
