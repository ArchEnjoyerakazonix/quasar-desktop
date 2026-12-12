#pragma once

#include <QJsonArray>
#include <QObject>
#include <QProcess>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>
#include <QtConcurrent/QtConcurrent>

namespace gf {

class StorageModel : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    // Physical Drive Telemetry (Total SSD)
    Q_PROPERTY(QString physicalDriveName READ physicalDriveName NOTIFY driveInfoChanged)
    Q_PROPERTY(double totalGb READ totalGb NOTIFY driveInfoChanged)
    Q_PROPERTY(double usedGb READ usedGb NOTIFY driveInfoChanged)
    Q_PROPERTY(double freeGb READ freeGb NOTIFY driveInfoChanged)
    Q_PROPERTY(double usedPercent READ usedPercent NOTIFY driveInfoChanged)
    Q_PROPERTY(QString driveHealthStr READ driveHealthStr CONSTANT)
    Q_PROPERTY(QString driveTempStr READ driveTempStr CONSTANT)

    // Root (/) Partition
    Q_PROPERTY(double rootTotalGb READ rootTotalGb NOTIFY volumesChanged)
    Q_PROPERTY(double rootUsedGb READ rootUsedGb NOTIFY volumesChanged)
    Q_PROPERTY(double rootFreeGb READ rootFreeGb NOTIFY volumesChanged)
    Q_PROPERTY(int rootUsedPercent READ rootUsedPercent NOTIFY volumesChanged)
    Q_PROPERTY(bool rootIsLowSpace READ rootIsLowSpace NOTIFY volumesChanged)

    // Home (/home) Partition
    Q_PROPERTY(double homeTotalGb READ homeTotalGb NOTIFY volumesChanged)
    Q_PROPERTY(double homeUsedGb READ homeUsedGb NOTIFY volumesChanged)
    Q_PROPERTY(double homeFreeGb READ homeFreeGb NOTIFY volumesChanged)
    Q_PROPERTY(int homeUsedPercent READ homeUsedPercent NOTIFY volumesChanged)

    // Cloud / Network Drives
    Q_PROPERTY(QVariantList cloudDrives READ cloudDrives NOTIFY volumesChanged)

    // Storage Breakdown
    Q_PROPERTY(double appsGb READ appsGb NOTIFY breakdownChanged)
    Q_PROPERTY(double tempGb READ tempGb NOTIFY breakdownChanged)
    Q_PROPERTY(double userGb READ userGb NOTIFY breakdownChanged)
    Q_PROPERTY(double systemGb READ systemGb NOTIFY breakdownChanged)
    Q_PROPERTY(double orphansGb READ orphansGb NOTIFY breakdownChanged)

    Q_PROPERTY(double totalReclaimableGb READ totalReclaimableGb NOTIFY breakdownChanged)
    Q_PROPERTY(bool isScanning READ isScanning NOTIFY scanningChanged)

    // Subpage Models
    Q_PROPERTY(QVariantList installedApps READ installedApps NOTIFY appsChanged)
    Q_PROPERTY(QVariantList diskList READ diskList NOTIFY disksChanged)

public:
    /// Монтирование и размонтирование — через udisksctl: он спрашивает
    /// разрешение у polkit и не требует ни root, ни записи в fstab.
    Q_INVOKABLE void mountPartition(const QString &devPath);
    Q_INVOKABLE void unmountPartition(const QString &devPath);
    Q_INVOKABLE void openPath(const QString &path);
    /// Разрушающие действия отданы зрелому инструменту: они стоят данных, а
    /// не времени, и проверить их можно только на настоящем диске.
    Q_INVOKABLE void openDiskUtility(const QString &devPath);

private:
    void runUdisks(const QStringList &args);
    static void collectVolumes(const QJsonArray &nodes, int depth, QVariantList &out);

public:
    Q_PROPERTY(QVariantList tempCategories READ tempCategories NOTIFY tempFilesChanged)
    Q_PROPERTY(QVariantList orphanPackages READ orphanPackages NOTIFY orphansChanged)
    Q_PROPERTY(QVariantList largeFiles READ largeFiles NOTIFY largeFilesChanged)

    // Storage Sense Settings
    Q_PROPERTY(bool storageSenseEnabled READ storageSenseEnabled WRITE setStorageSenseEnabled NOTIFY senseChanged)
    Q_PROPERTY(int storageSenseThreshold READ storageSenseThreshold WRITE setStorageSenseThreshold NOTIFY senseChanged)
    Q_PROPERTY(int storageSenseSchedule READ storageSenseSchedule WRITE setStorageSenseSchedule NOTIFY senseChanged)
    Q_PROPERTY(int storageSenseTrashDays READ storageSenseTrashDays WRITE setStorageSenseTrashDays NOTIFY senseChanged)

public:
    explicit StorageModel(QObject *parent = nullptr);
    ~StorageModel() override = default;

    QString physicalDriveName() const { return m_physicalDriveName; }
    double totalGb() const { return m_totalGb; }
    double usedGb() const { return m_usedGb; }
    double freeGb() const { return m_freeGb; }
    double usedPercent() const { return m_usedPercent; }
    /// Здоровье и температура — настоящие или никакие.
    ///
    /// Раньше здесь стояли «Good (Healthy)» и «38°C», напечатанные всегда и
    /// для любого диска. Такая строка не сообщение, а украшение: она не
    /// меняется, даже когда диск умирает. SMART без прав администратора не
    /// читается (smartctl отвечает «Permission denied»), поэтому здоровья
    /// здесь нет вовсе, а температура берётся из hwmon, где она есть.
    QString driveHealthStr() const;
    QString driveTempStr() const;

    double rootTotalGb() const { return m_rootTotalGb; }
    double rootUsedGb() const { return m_rootUsedGb; }
    double rootFreeGb() const { return m_rootFreeGb; }
    int rootUsedPercent() const { return m_rootUsedPercent; }
    bool rootIsLowSpace() const { return m_rootUsedPercent >= 75; }

    double homeTotalGb() const { return m_homeTotalGb; }
    double homeUsedGb() const { return m_homeUsedGb; }
    double homeFreeGb() const { return m_homeFreeGb; }
    int homeUsedPercent() const { return m_homeUsedPercent; }

    QVariantList cloudDrives() const { return m_cloudDrives; }

    double appsGb() const { return m_appsGb; }
    double tempGb() const { return m_tempGb; }
    double userGb() const { return m_userGb; }
    double systemGb() const { return m_systemGb; }
    double orphansGb() const { return m_orphansGb; }

    double totalReclaimableGb() const { return m_totalReclaimableGb; }
    bool isScanning() const { return m_isScanning; }

    QVariantList installedApps() const { return m_installedApps; }
    QVariantList diskList() const { return m_diskList; }
    QVariantList tempCategories() const { return m_tempCategories; }
    QVariantList orphanPackages() const { return m_orphanPackages; }
    QVariantList largeFiles() const { return m_largeFiles; }

    bool storageSenseEnabled() const { return m_storageSenseEnabled; }
    Q_INVOKABLE void setStorageSenseEnabled(bool enabled);

    int storageSenseThreshold() const { return m_storageSenseThreshold; }
    Q_INVOKABLE void setStorageSenseThreshold(int threshold);

    int storageSenseSchedule() const { return m_storageSenseSchedule; }
    Q_INVOKABLE void setStorageSenseSchedule(int schedule);

    int storageSenseTrashDays() const { return m_storageSenseTrashDays; }
    Q_INVOKABLE void setStorageSenseTrashDays(int days);

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void refreshApps();
    Q_INVOKABLE void refreshTempFiles();
    Q_INVOKABLE void refreshDisks();
    Q_INVOKABLE void refreshOrphans();
    Q_INVOKABLE void refreshLargeFiles();

    Q_INVOKABLE void cleanSelectedTemp(bool cleanPacman, bool cleanJournal, bool cleanCache, bool cleanTrash);
    Q_INVOKABLE void cleanOrphans();
    Q_INVOKABLE void uninstallPackage(const QString &pkgName, bool isFlatpak);

signals:
    void driveInfoChanged();
    void volumesChanged();
    void breakdownChanged();
    void scanningChanged();
    void appsChanged();
    void disksChanged();
    /// Действие не удалось — сказать вслух, а не молчать: отказ polkit и
    /// занятый раздел выглядят одинаково, если ничего не показывать.
    void diskActionFailed(const QString &message);
    void tempFilesChanged();
    void orphansChanged();
    void largeFilesChanged();
    void senseChanged();
    void operationCompleted(const QString &message, bool success);

private:
    void scanVolumesAndDrive();
    void scanBreakdownAsync();
    void scanDisksAsync();
    void scanAppsAsync();
    void scanTempFilesAsync();
    void scanOrphansAsync();
    void scanLargeFilesAsync();

    QString m_physicalDriveName = QStringLiteral("NVMe Solid State Drive (Phison 512 GB)");
    double m_totalGb = 476.9;
    double m_usedGb = 171.0;
    double m_freeGb = 305.9;
    double m_usedPercent = 36.0;

    double m_rootTotalGb = 46.0;
    double m_rootUsedGb = 35.0;
    double m_rootFreeGb = 9.4;
    int m_rootUsedPercent = 79;

    double m_homeTotalGb = 421.0;
    double m_homeUsedGb = 136.0;
    double m_homeFreeGb = 265.0;
    int m_homeUsedPercent = 34;

    QVariantList m_cloudDrives;

    double m_appsGb = 23.1;
    double m_tempGb = 4.2;
    double m_userGb = 136.0;
    double m_systemGb = 11.9;
    double m_orphansGb = 0.14;

    double m_totalReclaimableGb = 4.5;
    bool m_isScanning = false;

    QVariantList m_installedApps;
    QVariantList m_diskList;
    QVariantList m_tempCategories;
    QVariantList m_orphanPackages;
    QVariantList m_largeFiles;

    bool m_storageSenseEnabled = true;
    int m_storageSenseThreshold = 10;
    int m_storageSenseSchedule = 0;
    int m_storageSenseTrashDays = 30;

    QTimer m_refreshTimer;
};

} // namespace gf
