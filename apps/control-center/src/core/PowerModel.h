#pragma once

#include <QObject>
#include <QString>
#include <QProcess>
#include <QTimer>
#include <QtQml/qqml.h>

namespace gf {

class PowerModel : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    
    Q_PROPERTY(int batteryPercentage READ batteryPercentage NOTIFY batteryChanged)
    Q_PROPERTY(QString batteryState READ batteryState NOTIFY batteryChanged)
    Q_PROPERTY(QString timeRemaining READ timeRemaining NOTIFY batteryChanged)
    Q_PROPERTY(QString activeProfile READ activeProfile WRITE setActiveProfile NOTIFY profileChanged)
    
    // Battery Health & Technical Metrics
    Q_PROPERTY(bool hasBattery READ hasBattery NOTIFY batteryChanged)
    Q_PROPERTY(double energyRateW READ energyRateW NOTIFY batteryChanged)
    Q_PROPERTY(double voltageV READ voltageV NOTIFY batteryChanged)
    Q_PROPERTY(double energyFullWh READ energyFullWh NOTIFY batteryChanged)
    Q_PROPERTY(double energyDesignWh READ energyDesignWh NOTIFY batteryChanged)
    Q_PROPERTY(int healthPercentage READ healthPercentage NOTIFY batteryChanged)
    Q_PROPERTY(int cycleCount READ cycleCount NOTIFY batteryChanged)
    Q_PROPERTY(QString technology READ technology NOTIFY batteryChanged)
    Q_PROPERTY(QString vendor READ vendor NOTIFY batteryChanged)
    Q_PROPERTY(QString model READ model NOTIFY batteryChanged)
    
    // Battery Health Care & Limits
    Q_PROPERTY(int chargeLimit READ chargeLimit WRITE setChargeLimit NOTIFY chargeLimitChanged)
    
    // Screen & Sleep Timeout Settings
    Q_PROPERTY(int screenOffTimeoutIndex READ screenOffTimeoutIndex WRITE setScreenOffTimeoutIndex NOTIFY screenSleepChanged)
    Q_PROPERTY(int sleepTimeoutIndex READ sleepTimeoutIndex WRITE setSleepTimeoutIndex NOTIFY screenSleepChanged)
    Q_PROPERTY(int lidActionIndex READ lidActionIndex WRITE setLidActionIndex NOTIFY screenSleepChanged)

public:
    explicit PowerModel(QObject *parent = nullptr);

    int batteryPercentage() const { return m_batteryPercentage; }
    QString batteryState() const { return m_batteryState; }
    QString timeRemaining() const { return m_timeRemaining; }
    
    QString activeProfile() const { return m_activeProfile; }
    void setActiveProfile(const QString &profile);
    
    bool hasBattery() const { return m_hasBattery; }
    double energyRateW() const { return m_energyRateW; }
    double voltageV() const { return m_voltageV; }
    double energyFullWh() const { return m_energyFullWh; }
    double energyDesignWh() const { return m_energyDesignWh; }
    int healthPercentage() const { return m_healthPercentage; }
    int cycleCount() const { return m_cycleCount; }
    QString technology() const { return m_technology; }
    QString vendor() const { return m_vendor; }
    QString model() const { return m_model; }
    
    int chargeLimit() const { return m_chargeLimit; }
    void setChargeLimit(int limit);
    
    int screenOffTimeoutIndex() const { return m_screenOffTimeoutIndex; }
    void setScreenOffTimeoutIndex(int idx);
    
    int sleepTimeoutIndex() const { return m_sleepTimeoutIndex; }
    void setSleepTimeoutIndex(int idx);
    
    int lidActionIndex() const { return m_lidActionIndex; }
    void setLidActionIndex(int idx);
    
    Q_INVOKABLE void refresh();

    /// Row index of the "turn off screen" dropdown -> minutes (0 = never).
    static int minutesForScreenOffIndex(int index);
    /// Row index of the "put device to sleep" dropdown -> minutes (0 = never).
    static int minutesForSleepIndex(int index);

signals:
    void batteryChanged();
    void profileChanged();
    void chargeLimitChanged();
    void screenSleepChanged();

private:
    void parseSysfsBattery();
    void parseUpower();
    void parsePowerProfile();
    void parseChargeLimit();
    void syncScreenSleepSettings();

    int m_batteryPercentage = 100;
    QString m_batteryState = "unknown";
    QString m_timeRemaining = "";
    QString m_activeProfile = "balanced";
    
    bool m_hasBattery = true;
    double m_energyRateW = 0.0;
    double m_voltageV = 0.0;
    double m_energyFullWh = 0.0;
    double m_energyDesignWh = 0.0;
    int m_healthPercentage = 100;
    int m_cycleCount = 0;
    QString m_technology = "Li-ion";
    QString m_vendor = "ASUSTeK";
    QString m_model = "ASUS Battery";
    
    int m_chargeLimit = 100;
    int m_screenOffTimeoutIndex = 1; // 5 mins
    int m_sleepTimeoutIndex = 1;     // 15 mins
    int m_lidActionIndex = 0;        // Suspend
    
    QTimer m_pollTimer;
};

} // namespace gf
