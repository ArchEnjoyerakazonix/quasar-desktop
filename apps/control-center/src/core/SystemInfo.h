#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

class SystemInfo : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QString userName READ userName CONSTANT)
    Q_PROPERTY(QString hostName READ hostName NOTIFY hostNameChanged)
    Q_PROPERTY(QString distro READ distro CONSTANT)
    Q_PROPERTY(QString kernel READ kernel CONSTANT)
    Q_PROPERTY(QString session READ session CONSTANT)
    Q_PROPERTY(QString shellVersion READ shellVersion CONSTANT)
    Q_PROPERTY(QString cpuModel READ cpuModel CONSTANT)
    Q_PROPERTY(QString ramAmount READ ramAmount CONSTANT)
    Q_PROPERTY(QString gpuModel READ gpuModel CONSTANT)
    Q_PROPERTY(QVariantList gpuList READ gpuList NOTIFY gpusChanged)
    Q_PROPERTY(QString deviceModel READ deviceModel CONSTANT)
    Q_PROPERTY(QString deviceVendor READ deviceVendor CONSTANT)
    Q_PROPERTY(QString chassisType READ chassisType CONSTANT)
    Q_PROPERTY(QString biosVersion READ biosVersion CONSTANT)
    Q_PROPERTY(QString uptime READ uptime NOTIFY uptimeChanged)
    
    Q_PROPERTY(int availableUpdatesCount READ availableUpdatesCount NOTIFY updatesChanged)
    Q_PROPERTY(int pacmanUpdatesCount READ pacmanUpdatesCount NOTIFY updatesChanged)
    Q_PROPERTY(int aurUpdatesCount READ aurUpdatesCount NOTIFY updatesChanged)
    Q_PROPERTY(int flatpakUpdatesCount READ flatpakUpdatesCount NOTIFY updatesChanged)
    Q_PROPERTY(QString updatesSummary READ updatesSummary NOTIFY updatesChanged)
    Q_PROPERTY(bool isCheckingUpdates READ isCheckingUpdates NOTIFY updatesChanged)

    Q_PROPERTY(QString diskUsage READ diskUsage NOTIFY diskChanged)
    Q_PROPERTY(double diskFreeGb READ diskFreeGb NOTIFY diskChanged)
    Q_PROPERTY(double diskTotalGb READ diskTotalGb NOTIFY diskChanged)
    Q_PROPERTY(double diskUsedGb READ diskUsedGb NOTIFY diskChanged)
    Q_PROPERTY(QString wifiSsid READ wifiSsid NOTIFY wifiChanged)

public:
    explicit SystemInfo(QObject *parent = nullptr);
    ~SystemInfo() override = default;

    QString userName() const;
    QString hostName() const;
    QString distro() const;
    QString kernel() const;
    QString session() const;
    QString shellVersion() const;
    QString cpuModel() const;
    QString ramAmount() const;
    QString gpuModel() const;
    QVariantList gpuList() const { return m_gpuList; }
    QString deviceModel() const;
    QString deviceVendor() const;
    QString chassisType() const;
    QString biosVersion() const;
    QString uptime() const;

    int availableUpdatesCount() const { return m_availableUpdatesCount; }
    int pacmanUpdatesCount() const { return m_pacmanUpdatesCount; }
    int aurUpdatesCount() const { return m_aurUpdatesCount; }
    int flatpakUpdatesCount() const { return m_flatpakUpdatesCount; }
    QString updatesSummary() const { return m_updatesSummary; }
    bool isCheckingUpdates() const { return m_isCheckingUpdates; }

    QString diskUsage() const;
    double diskFreeGb() const;
    double diskTotalGb() const;
    double diskUsedGb() const;
    QString wifiSsid() const;

    Q_INVOKABLE void copyToClipboard(const QString &text);
    Q_INVOKABLE void cleanCache();
    Q_INVOKABLE void setCursor(const QString &theme, int size);
    Q_INVOKABLE void setMatugenAccent(const QString &hexColor);
    Q_INVOKABLE void setHostName(const QString &newName);
    Q_INVOKABLE void checkUpdates();
    Q_INVOKABLE void performSystemUpgrade();
    Q_INVOKABLE QString getFullSpecs() const;

signals:
    void hostNameChanged();
    void uptimeChanged();
    void updatesChanged();
    void gpusChanged();
    void diskChanged();
    void wifiChanged();
    void cacheCleaned(const QString &result);
    void updateCheckFinished(const QString &message, int count);

private:
    void refreshUptime();
    void scanGpus();

    QVariantList m_gpuList;
    int m_availableUpdatesCount = 0;
    int m_pacmanUpdatesCount = 0;
    int m_aurUpdatesCount = 0;
    int m_flatpakUpdatesCount = 0;
    QString m_updatesSummary = QStringLiteral("Check for updates (Pacman, AUR, Flatpak)");
    bool m_isCheckingUpdates = false;
    QString m_uptimeStr;
    QTimer m_uptimeTimer;
};
