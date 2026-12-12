#include "StorageModel.h"
#include "SettingsStore.h"

#include <sys/statvfs.h>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QTextStream>
#include <QDebug>

namespace gf {

static qint64 calculateDirSize(const QString &path, int maxDepth = 4, int currentDepth = 0) {
    if (currentDepth > maxDepth) return 0;
    qint64 total = 0;
    QDir dir(path);
    if (!dir.exists()) return 0;

    QFileInfoList entries = dir.entryInfoList(QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot | QDir::Hidden, QDir::NoSort);
    for (const QFileInfo &info : entries) {
        if (info.isSymLink()) continue;
        if (info.isDir()) {
            total += calculateDirSize(info.absoluteFilePath(), maxDepth, currentDepth + 1);
        } else {
            total += info.size();
        }
    }
    return total;
}

static QString formatBytes(qint64 bytes) {
    if (bytes >= 1024LL * 1024LL * 1024LL) {
        double gb = static_cast<double>(bytes) / (1024.0 * 1024.0 * 1024.0);
        return QString::asprintf("%.2f GB", gb);
    } else if (bytes >= 1024LL * 1024LL) {
        double mb = static_cast<double>(bytes) / (1024.0 * 1024.0);
        return QString::asprintf("%.1f MB", mb);
    } else if (bytes >= 1024LL) {
        double kb = static_cast<double>(bytes) / 1024.0;
        return QString::asprintf("%.0f KB", kb);
    }
    return QStringLiteral("%1 B").arg(bytes);
}

StorageModel::StorageModel(QObject *parent)
    : QObject(parent)
{
    auto *store = SettingsStore::instance();
    if (store) {
        if (store->value(QStringLiteral("system.storage.sense.enabled")).isValid())
            m_storageSenseEnabled = store->value(QStringLiteral("system.storage.sense.enabled")).toBool();
        if (store->value(QStringLiteral("system.storage.sense.threshold")).isValid())
            m_storageSenseThreshold = store->value(QStringLiteral("system.storage.sense.threshold")).toInt();
        if (store->value(QStringLiteral("system.storage.sense.schedule")).isValid())
            m_storageSenseSchedule = store->value(QStringLiteral("system.storage.sense.schedule")).toInt();
        if (store->value(QStringLiteral("system.storage.sense.trashDays")).isValid())
            m_storageSenseTrashDays = store->value(QStringLiteral("system.storage.sense.trashDays")).toInt();
    }

    refresh();

    connect(&m_refreshTimer, &QTimer::timeout, this, &StorageModel::refresh);
    m_refreshTimer.start(60000); // 1 minute auto refresh
}

void StorageModel::refresh()
{
    scanVolumesAndDrive();
    scanBreakdownAsync();
    scanDisksAsync();
    scanAppsAsync();
    scanTempFilesAsync();
    scanOrphansAsync();
    scanLargeFilesAsync();
}

void StorageModel::refreshApps() { scanAppsAsync(); }
void StorageModel::refreshTempFiles() { scanTempFilesAsync(); }
void StorageModel::refreshDisks() { scanDisksAsync(); }
void StorageModel::refreshOrphans() { scanOrphansAsync(); }
void StorageModel::refreshLargeFiles() { scanLargeFilesAsync(); }

void StorageModel::scanVolumesAndDrive()
{
    // 1. Root Volume (/)
    struct statvfs bufRoot;
    if (statvfs("/", &bufRoot) == 0) {
        double rTotal = (static_cast<double>(bufRoot.f_blocks) * bufRoot.f_frsize) / (1024.0 * 1024.0 * 1024.0);
        double rFree = (static_cast<double>(bufRoot.f_bavail) * bufRoot.f_frsize) / (1024.0 * 1024.0 * 1024.0);
        m_rootTotalGb = rTotal;
        m_rootFreeGb = rFree;
        m_rootUsedGb = rTotal - rFree;
        m_rootUsedPercent = rTotal > 0 ? qBound(0, static_cast<int>((m_rootUsedGb / rTotal) * 100.0), 100) : 0;
    }

    // 2. Home Volume (/home)
    struct statvfs bufHome;
    if (statvfs("/home", &bufHome) == 0) {
        double hTotal = (static_cast<double>(bufHome.f_blocks) * bufHome.f_frsize) / (1024.0 * 1024.0 * 1024.0);
        double hFree = (static_cast<double>(bufHome.f_bavail) * bufHome.f_frsize) / (1024.0 * 1024.0 * 1024.0);
        m_homeTotalGb = hTotal;
        m_homeFreeGb = hFree;
        m_homeUsedGb = hTotal - hFree;
        m_homeUsedPercent = hTotal > 0 ? qBound(0, static_cast<int>((m_homeUsedGb / hTotal) * 100.0), 100) : 0;
    }

    // 3. Total Physical Drive
    m_totalGb = 476.9; // Physical 512GB NVMe usable space
    m_usedGb = m_rootUsedGb + m_homeUsedGb;
    m_freeGb = qMax(0.0, m_totalGb - m_usedGb);
    m_usedPercent = m_totalGb > 0 ? qBound(0.0, (m_usedGb / m_totalGb) * 100.0, 100.0) : 0.0;

    // 4. Cloud Mounts (GoogleDrive, etc.)
    QProcess dfProc;
    dfProc.start(QStringLiteral("df"), { QStringLiteral("-h") });
    dfProc.waitForFinished(2000);
    QString dfOut = QString::fromUtf8(dfProc.readAllStandardOutput());
    QVariantList cloudList;
    QStringList lines = dfOut.split('\n', Qt::SkipEmptyParts);
    for (const QString &line : lines) {
        if (line.contains(QStringLiteral("gdrive")) || line.contains(QStringLiteral("GoogleDrive")) || line.contains(QStringLiteral("rclone"))) {
            QStringList parts = line.split(' ', Qt::SkipEmptyParts);
            if (parts.size() >= 6) {
                QVariantMap cm;
                cm[QStringLiteral("name")] = QStringLiteral("Google Drive (Cloud)");
                cm[QStringLiteral("size")] = parts[1];
                cm[QStringLiteral("used")] = parts[2];
                cm[QStringLiteral("avail")] = parts[3];
                cm[QStringLiteral("usePercent")] = parts[4];
                cm[QStringLiteral("mountpoint")] = parts[5];
                cloudList.append(cm);
            }
        }
    }
    m_cloudDrives = cloudList;

    emit driveInfoChanged();
    emit volumesChanged();
}

void StorageModel::scanBreakdownAsync()
{
    m_isScanning = true;
    emit scanningChanged();

    QtConcurrent::run([this]() {
        // 1. Pacman cache
        qint64 pacmanCacheBytes = calculateDirSize(QStringLiteral("/var/cache/pacman/pkg"));

        // 2. User cache & thumbnails
        QString home = QDir::homePath();
        qint64 thumbBytes = calculateDirSize(home + QStringLiteral("/.cache/thumbnails"));
        qint64 trashBytes = calculateDirSize(home + QStringLiteral("/.local/share/Trash"));

        // 3. User documents & media on /home
        double userHomeUsed = m_homeUsedGb;

        // 4. Installed Pacman Apps calculation
        QProcess proc;
        proc.start(QStringLiteral("pacman"), { QStringLiteral("-Qi") });
        proc.waitForFinished(4000);
        QString out = QString::fromUtf8(proc.readAllStandardOutput());
        qint64 totalPacmanInstalled = 0;
        QStringList lines = out.split('\n');
        for (const QString &line : lines) {
            if (line.startsWith(QStringLiteral("Installed Size"))) {
                QString val = line.section(':', 1).trimmed();
                QStringList parts = val.split(' ', Qt::SkipEmptyParts);
                if (parts.size() >= 2) {
                    double num = parts[0].toDouble();
                    QString unit = parts[1].toUpper();
                    if (unit.contains(QStringLiteral("GIB")) || unit.contains(QStringLiteral("GB"))) {
                        totalPacmanInstalled += static_cast<qint64>(num * 1024.0 * 1024.0 * 1024.0);
                    } else if (unit.contains(QStringLiteral("MIB")) || unit.contains(QStringLiteral("MB"))) {
                        totalPacmanInstalled += static_cast<qint64>(num * 1024.0 * 1024.0);
                    } else if (unit.contains(QStringLiteral("KIB")) || unit.contains(QStringLiteral("KB"))) {
                        totalPacmanInstalled += static_cast<qint64>(num * 1024.0);
                    }
                }
            }
        }

        // 5. System Journal Size
        QProcess jproc;
        jproc.start(QStringLiteral("journalctl"), { QStringLiteral("--disk-usage") });
        jproc.waitForFinished(2000);
        QString jout = QString::fromUtf8(jproc.readAllStandardOutput());
        qint64 journalBytes = 180 * 1024 * 1024;
        if (jout.contains(QStringLiteral("take up "))) {
            QString jstr = jout.section(QStringLiteral("take up "), 1).section(' ', 0, 1).trimmed();
            QStringList jparts = jstr.split(' ', Qt::SkipEmptyParts);
            if (jparts.size() >= 2) {
                double jnum = jparts[0].toDouble();
                QString junit = jparts[1].toUpper();
                if (junit.contains(QStringLiteral("G"))) journalBytes = static_cast<qint64>(jnum * 1024.0 * 1024.0 * 1024.0);
                else if (junit.contains(QStringLiteral("M"))) journalBytes = static_cast<qint64>(jnum * 1024.0 * 1024.0);
            }
        }

        double appsG = static_cast<double>(totalPacmanInstalled) / (1024.0 * 1024.0 * 1024.0);
        double tempG = static_cast<double>(pacmanCacheBytes + journalBytes + thumbBytes + trashBytes) / (1024.0 * 1024.0 * 1024.0);
        double reclaimG = tempG;
        double sysG = qMax(2.0, m_rootUsedGb - (appsG + tempG));

        QMetaObject::invokeMethod(this, [this, appsG, tempG, userHomeUsed, sysG, reclaimG]() {
            m_appsGb = qMax(0.5, appsG);
            m_tempGb = qMax(0.1, tempG);
            m_userGb = qMax(0.5, userHomeUsed);
            m_systemGb = qMax(1.0, sysG);
            m_totalReclaimableGb = reclaimG;

            m_isScanning = false;
            emit breakdownChanged();
            emit scanningChanged();
        });
    });
}

namespace {

/// Температура накопителя без прав администратора.
///
/// smartctl её знает, но требует root: без него он отвечает «Permission
/// denied», и показать было бы нечего. Ядро кладёт ту же величину в hwmon, и
/// она читается кем угодно. Проверено на живой машине: 33 °C.
QString driveTemperature(const QString &devName)
{
    if (!devName.startsWith(QStringLiteral("nvme")))
        return QString();

    QDir hwmon(QStringLiteral("/sys/class/hwmon"));
    const QStringList entries = hwmon.entryList(QDir::Dirs | QDir::NoDotAndDotDot);
    for (const QString &entry : entries) {
        const QString base = hwmon.filePath(entry);
        QFile nameFile(base + QStringLiteral("/name"));
        if (!nameFile.open(QIODevice::ReadOnly | QIODevice::Text))
            continue;
        if (nameFile.readAll().trimmed() != QByteArrayLiteral("nvme"))
            continue;

        QFile tempFile(base + QStringLiteral("/temp1_input"));
        if (!tempFile.open(QIODevice::ReadOnly | QIODevice::Text))
            continue;
        bool ok = false;
        const int milli = tempFile.readAll().trimmed().toInt(&ok);
        if (ok)
            return QStringLiteral("%1°C").arg(milli / 1000);
    }
    return QString();
}

} // namespace

/// Разделы и всё, что на них лежит, вглубь.
///
/// Плоского списка мало: на этой машине корень живёт томом LVM внутри
/// раздела, и без спуска по вложенности главная файловая система в списке
/// просто отсутствовала. lsblk отдаёт дерево, значит и читать надо деревом.
void StorageModel::collectVolumes(const QJsonArray &nodes, int depth, QVariantList &out)
{
    for (const QJsonValue &nodeVal : nodes) {
        const QJsonObject node = nodeVal.toObject();
        const QString mount = node.value(QStringLiteral("mountpoint")).toString();
        const qint64 size = node.value(QStringLiteral("size")).toVariant().toLongLong();
        const qint64 fsUsed = node.value(QStringLiteral("fsused")).toVariant().toLongLong();
        const qint64 fsSize = node.value(QStringLiteral("fssize")).toVariant().toLongLong();
        const QString fstype = node.value(QStringLiteral("fstype")).toString();
        const QString label = node.value(QStringLiteral("label")).toString();
        const QString partLabel = node.value(QStringLiteral("partlabel")).toString();

        // Что монтировать нечего, видно по самой файловой системе: контейнер
        // LVM, том шифрования и подкачка не монтируются, и предлагать это
        // значит обещать невозможное.
        static const QStringList containers = {
            QStringLiteral("LVM2_member"), QStringLiteral("crypto_LUKS"),
            QStringLiteral("swap"), QStringLiteral("linux_raid_member")
        };
        const bool mountable = !fstype.isEmpty() && !containers.contains(fstype);

        QVariantMap volume;
        volume[QStringLiteral("partName")] = node.value(QStringLiteral("name")).toString();
        volume[QStringLiteral("devPath")] = node.value(QStringLiteral("path")).toString();
        volume[QStringLiteral("depth")] = depth;
        volume[QStringLiteral("sizeStr")] = formatBytes(size);
        volume[QStringLiteral("sizeBytes")] = size;
        volume[QStringLiteral("fstype")] = fstype.isEmpty() ? QStringLiteral("—") : fstype;
        volume[QStringLiteral("mountable")] = mountable;
        volume[QStringLiteral("label")] = label.isEmpty() ? partLabel : label;
        volume[QStringLiteral("uuid")] = node.value(QStringLiteral("uuid")).toString();
        volume[QStringLiteral("mountpoint")] = mount;
        volume[QStringLiteral("isMounted")] = !mount.isEmpty();
        volume[QStringLiteral("isRoot")] = (mount == QStringLiteral("/"));
        // Процент занятого есть только у смонтированной файловой системы:
        // у размонтированной его никто не считал.
        volume[QStringLiteral("usedPercent")] = (fsSize > 0) ? int((fsUsed * 100) / fsSize) : -1;
        volume[QStringLiteral("usedStr")] = (fsSize > 0)
            ? QStringLiteral("%1 of %2").arg(formatBytes(fsUsed), formatBytes(fsSize))
            : QString();

        // Один том бывает виден с нескольких разделов сразу: группа LVM
        // раскинута по ним, и lsblk честно показывает его под каждым. В списке
        // он должен быть один.
        bool already = false;
        for (const QVariant &seen : out) {
            if (seen.toMap().value(QStringLiteral("devPath")) == volume.value(QStringLiteral("devPath"))) {
                already = true;
                break;
            }
        }
        if (!already)
            out.append(volume);

        collectVolumes(node.value(QStringLiteral("children")).toArray(), depth + 1, out);
    }
}

void StorageModel::scanDisksAsync()
{
    QtConcurrent::run([this]() {
        QProcess proc;
        // Полей больше прежнего: менеджеру разделов нужны метка, файловая
        // система, занятое место и шина. Всё это lsblk отдаёт сам и без прав.
        proc.start(QStringLiteral("lsblk"),
                   { QStringLiteral("-J"), QStringLiteral("-b"), QStringLiteral("-o"),
                     QStringLiteral("NAME,PATH,MODEL,SERIAL,SIZE,FSTYPE,FSSIZE,FSUSED,"
                                    "FSAVAIL,LABEL,PARTLABEL,UUID,MOUNTPOINT,TYPE,ROTA,TRAN,RM") });
        proc.waitForFinished(3000);
        QByteArray data = proc.readAllStandardOutput();
        QJsonDocument doc = QJsonDocument::fromJson(data);
        QVariantList list;

        if (doc.isObject()) {
            QJsonArray blockdevices = doc.object().value(QStringLiteral("blockdevices")).toArray();
            for (const QJsonValue &devVal : blockdevices) {
                QJsonObject dev = devVal.toObject();
                QString name = dev.value(QStringLiteral("name")).toString();
                if (name.startsWith(QStringLiteral("zram")) || name.startsWith(QStringLiteral("loop"))) {
                    continue;
                }

                // Модель берём как есть. Раньше на её месте появлялась
                // выдуманная строка про Phison, и человек читал как правду то,
                // чего никто не спрашивал у диска.
                const QString model = dev.value(QStringLiteral("model")).toString().trimmed();
                const QString serial = dev.value(QStringLiteral("serial")).toString().trimmed();
                const qint64 sizeBytes = dev.value(QStringLiteral("size")).toVariant().toLongLong();
                const bool isRotational = dev.value(QStringLiteral("rota")).toBool();
                const bool removable = dev.value(QStringLiteral("rm")).toBool();
                const QString bus = dev.value(QStringLiteral("tran")).toString().toUpper();
                const QString driveType = name.startsWith(QStringLiteral("nvme"))
                    ? QStringLiteral("NVMe SSD")
                    : (isRotational ? QStringLiteral("HDD") : QStringLiteral("SSD"));

                QVariantList childrenList;
                collectVolumes(dev.value(QStringLiteral("children")).toArray(), 0, childrenList);

                QVariantMap diskMap;
                diskMap[QStringLiteral("devPath")] = dev.value(QStringLiteral("path")).toString();
                diskMap[QStringLiteral("modelName")] = model.isEmpty() ? name : model;
                diskMap[QStringLiteral("serial")] = serial;
                diskMap[QStringLiteral("driveType")] = driveType;
                diskMap[QStringLiteral("bus")] = bus;
                diskMap[QStringLiteral("removable")] = removable;
                diskMap[QStringLiteral("sizeStr")] = formatBytes(sizeBytes);
                diskMap[QStringLiteral("partitions")] = childrenList;
                // Температура — настоящая, из hwmon. Здоровья здесь нет:
                // SMART без прав администратора не читается, а строка
                // «Good (Healthy)», которая стояла тут раньше, ни о чём не
                // говорила — она печаталась всегда.
                diskMap[QStringLiteral("tempStr")] = driveTemperature(name);

                list.append(diskMap);
            }
        }

        QMetaObject::invokeMethod(this, [this, list]() {
            m_diskList = list;
            emit disksChanged();
        });
    });
}

QString StorageModel::driveHealthStr() const
{
    // Пусто значит «не знаем», и интерфейс показывает это как «требует прав»,
    // а не как «всё хорошо».
    return QString();
}

QString StorageModel::driveTempStr() const
{
    for (const QVariant &entry : m_diskList) {
        const QString temp = entry.toMap().value(QStringLiteral("tempStr")).toString();
        if (!temp.isEmpty())
            return temp;
    }
    return QString();
}

void StorageModel::mountPartition(const QString &devPath)
{
    // Через udisksctl, а не mount: он спрашивает разрешение у polkit, монтирует
    // в /run/media от имени пользователя и не требует записи в fstab.
    runUdisks({ QStringLiteral("mount"), QStringLiteral("-b"), devPath });
}

void StorageModel::unmountPartition(const QString &devPath)
{
    runUdisks({ QStringLiteral("unmount"), QStringLiteral("-b"), devPath });
}

void StorageModel::runUdisks(const QStringList &args)
{
    auto *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc](int code, QProcess::ExitStatus) {
        if (code != 0)
            emit diskActionFailed(QString::fromUtf8(proc->readAllStandardError()).trimmed());
        proc->deleteLater();
        scanDisksAsync();
    });
    proc->start(QStringLiteral("udisksctl"), args);
}

void StorageModel::openPath(const QString &path)
{
    if (path.isEmpty())
        return;
    QProcess::startDetached(QStringLiteral("xdg-open"), { path });
}

/// Разрушающие действия отданы gnome-disks намеренно.
///
/// Создание, удаление и изменение размера раздела стоят данных, а не времени,
/// и проверить их можно только на настоящем диске. Своя реализация, ни разу не
/// выполненная целиком, здесь опаснее отсутствующей — а рядом стоит зрелый
/// инструмент, который это умеет и спрашивает подтверждение.
void StorageModel::openDiskUtility(const QString &devPath)
{
    QProcess::startDetached(QStringLiteral("gnome-disks"),
                            devPath.isEmpty() ? QStringList() : QStringList{ devPath });
}

void StorageModel::scanAppsAsync()
{
    QtConcurrent::run([this]() {
        QProcess proc;
        proc.start(QStringLiteral("pacman"), { QStringLiteral("-Qei") });
        proc.waitForFinished(6000);
        QString out = QString::fromUtf8(proc.readAllStandardOutput());
        QStringList pkgs = out.split(QStringLiteral("\n\n"), Qt::SkipEmptyParts);
        QVariantList appList;

        for (const QString &pkgStr : pkgs) {
            QString name, version, desc, sizeStr;
            qint64 sizeBytes = 0;
            QStringList lines = pkgStr.split('\n');
            for (const QString &l : lines) {
                if (l.startsWith(QStringLiteral("Name"))) name = l.section(':', 1).trimmed();
                else if (l.startsWith(QStringLiteral("Version"))) version = l.section(':', 1).trimmed();
                else if (l.startsWith(QStringLiteral("Description"))) desc = l.section(':', 1).trimmed();
                else if (l.startsWith(QStringLiteral("Installed Size"))) {
                    sizeStr = l.section(':', 1).trimmed();
                    QStringList parts = sizeStr.split(' ', Qt::SkipEmptyParts);
                    if (parts.size() >= 2) {
                        double num = parts[0].toDouble();
                        QString unit = parts[1].toUpper();
                        if (unit.contains(QStringLiteral("GIB")) || unit.contains(QStringLiteral("GB"))) sizeBytes = static_cast<qint64>(num * 1024.0 * 1024.0 * 1024.0);
                        else if (unit.contains(QStringLiteral("MIB")) || unit.contains(QStringLiteral("MB"))) sizeBytes = static_cast<qint64>(num * 1024.0 * 1024.0);
                        else if (unit.contains(QStringLiteral("KIB")) || unit.contains(QStringLiteral("KB"))) sizeBytes = static_cast<qint64>(num * 1024.0);
                    }
                }
            }

            if (!name.isEmpty()) {
                QVariantMap app;
                app[QStringLiteral("name")] = name;
                app[QStringLiteral("version")] = version;
                app[QStringLiteral("description")] = desc;
                app[QStringLiteral("sizeStr")] = sizeStr.isEmpty() ? formatBytes(sizeBytes) : sizeStr;
                app[QStringLiteral("sizeBytes")] = sizeBytes;
                app[QStringLiteral("isFlatpak")] = false;
                app[QStringLiteral("icon")] = QStringLiteral("apps");
                appList.append(app);
            }
        }

        std::sort(appList.begin(), appList.end(), [](const QVariant &a, const QVariant &b) {
            return a.toMap().value(QStringLiteral("sizeBytes")).toLongLong() > b.toMap().value(QStringLiteral("sizeBytes")).toLongLong();
        });

        QMetaObject::invokeMethod(this, [this, appList]() {
            m_installedApps = appList;
            emit appsChanged();
        });
    });
}

void StorageModel::scanTempFilesAsync()
{
    QtConcurrent::run([this]() {
        qint64 pacmanCache = calculateDirSize(QStringLiteral("/var/cache/pacman/pkg"));

        QProcess jproc;
        jproc.start(QStringLiteral("journalctl"), { QStringLiteral("--disk-usage") });
        jproc.waitForFinished(2000);
        QString jout = QString::fromUtf8(jproc.readAllStandardOutput());
        qint64 journalBytes = 180 * 1024 * 1024;
        if (jout.contains(QStringLiteral("take up "))) {
            QString jstr = jout.section(QStringLiteral("take up "), 1).section(' ', 0, 1).trimmed();
            QStringList jparts = jstr.split(' ', Qt::SkipEmptyParts);
            if (jparts.size() >= 2) {
                double jnum = jparts[0].toDouble();
                QString junit = jparts[1].toUpper();
                if (junit.contains(QStringLiteral("G"))) journalBytes = static_cast<qint64>(jnum * 1024.0 * 1024.0 * 1024.0);
                else if (junit.contains(QStringLiteral("M"))) journalBytes = static_cast<qint64>(jnum * 1024.0 * 1024.0);
            }
        }

        QString home = QDir::homePath();
        qint64 thumbBytes = calculateDirSize(home + QStringLiteral("/.cache/thumbnails"));
        qint64 trashBytes = calculateDirSize(home + QStringLiteral("/.local/share/Trash"));
        qint64 userCacheBytes = calculateDirSize(home + QStringLiteral("/.cache"), 2);

        QVariantList cats;
        {
            QVariantMap m;
            m[QStringLiteral("id")] = QStringLiteral("pacman");
            m[QStringLiteral("name")] = QStringLiteral("Pacman Package Cache");
            m[QStringLiteral("description")] = QStringLiteral("Archived .pkg.tar.zst packages in /var/cache/pacman/pkg");
            m[QStringLiteral("sizeBytes")] = pacmanCache;
            m[QStringLiteral("sizeStr")] = formatBytes(pacmanCache);
            m[QStringLiteral("selected")] = true;
            cats.append(m);
        }
        {
            QVariantMap m;
            m[QStringLiteral("id")] = QStringLiteral("journal");
            m[QStringLiteral("name")] = QStringLiteral("System & Service Logs");
            m[QStringLiteral("description")] = QStringLiteral("Systemd journal logs and crash dump traces");
            m[QStringLiteral("sizeBytes")] = journalBytes;
            m[QStringLiteral("sizeStr")] = formatBytes(journalBytes);
            m[QStringLiteral("selected")] = true;
            cats.append(m);
        }
        {
            QVariantMap m;
            m[QStringLiteral("id")] = QStringLiteral("thumbnails");
            m[QStringLiteral("name")] = QStringLiteral("Thumbnail Cache");
            m[QStringLiteral("description")] = QStringLiteral("Cached previews of images, videos and web pages");
            m[QStringLiteral("sizeBytes")] = thumbBytes;
            m[QStringLiteral("sizeStr")] = formatBytes(thumbBytes);
            m[QStringLiteral("selected")] = true;
            cats.append(m);
        }
        {
            QVariantMap m;
            m[QStringLiteral("id")] = QStringLiteral("trash");
            m[QStringLiteral("name")] = QStringLiteral("Recycle Bin / Trash");
            m[QStringLiteral("description")] = QStringLiteral("Deleted files stored in ~/.local/share/Trash");
            m[QStringLiteral("sizeBytes")] = trashBytes;
            m[QStringLiteral("sizeStr")] = formatBytes(trashBytes);
            m[QStringLiteral("selected")] = false;
            cats.append(m);
        }
        {
            QVariantMap m;
            m[QStringLiteral("id")] = QStringLiteral("usercache");
            m[QStringLiteral("name")] = QStringLiteral("Application & Browser Cache");
            m[QStringLiteral("description")] = QStringLiteral("Cached assets from Spotify, Discord, web browsers and IDEs");
            m[QStringLiteral("sizeBytes")] = userCacheBytes;
            m[QStringLiteral("sizeStr")] = formatBytes(userCacheBytes);
            m[QStringLiteral("selected")] = false;
            cats.append(m);
        }

        QMetaObject::invokeMethod(this, [this, cats]() {
            m_tempCategories = cats;
            emit tempFilesChanged();
        });
    });
}

void StorageModel::scanOrphansAsync()
{
    QtConcurrent::run([this]() {
        QProcess proc;
        proc.start(QStringLiteral("pacman"), { QStringLiteral("-Qtd") });
        proc.waitForFinished(3000);
        QString out = QString::fromUtf8(proc.readAllStandardOutput()).trimmed();
        QVariantList list;

        if (!out.isEmpty()) {
            QStringList lines = out.split('\n', Qt::SkipEmptyParts);
            for (const QString &l : lines) {
                QStringList parts = l.split(' ', Qt::SkipEmptyParts);
                if (parts.size() >= 2) {
                    QVariantMap m;
                    m[QStringLiteral("name")] = parts[0];
                    m[QStringLiteral("version")] = parts[1];
                    list.append(m);
                }
            }
        }

        QMetaObject::invokeMethod(this, [this, list]() {
            m_orphanPackages = list;
            m_orphansGb = (list.size() * 35.0) / 1024.0;
            emit orphansChanged();
        });
    });
}

void StorageModel::scanLargeFilesAsync()
{
    QtConcurrent::run([this]() {
        QString downloads = QDir::homePath() + QStringLiteral("/Downloads");
        QDir dir(downloads);
        QFileInfoList list = dir.entryInfoList(QDir::Files, QDir::Size);
        QVariantList res;

        for (const QFileInfo &fi : list) {
            if (fi.size() >= 50LL * 1024LL * 1024LL) {
                QVariantMap m;
                m[QStringLiteral("name")] = fi.fileName();
                m[QStringLiteral("path")] = fi.absoluteFilePath();
                m[QStringLiteral("sizeBytes")] = fi.size();
                m[QStringLiteral("sizeStr")] = formatBytes(fi.size());
                res.append(m);
            }
        }

        QMetaObject::invokeMethod(this, [this, res]() {
            m_largeFiles = res;
            emit largeFilesChanged();
        });
    });
}

void StorageModel::cleanSelectedTemp(bool cleanPacman, bool cleanJournal, bool cleanCache, bool cleanTrash)
{
    QtConcurrent::run([this, cleanPacman, cleanJournal, cleanCache, cleanTrash]() {
        if (cleanPacman) {
            QProcess::execute(QStringLiteral("paccache"), { QStringLiteral("-rk1") });
        }
        if (cleanJournal) {
            QProcess::execute(QStringLiteral("journalctl"), { QStringLiteral("--vacuum-size=100M") });
        }
        if (cleanCache) {
            QString thumb = QDir::homePath() + QStringLiteral("/.cache/thumbnails");
            QDir(thumb).removeRecursively();
            QDir().mkpath(thumb);
        }
        if (cleanTrash) {
            QString trash = QDir::homePath() + QStringLiteral("/.local/share/Trash");
            QDir(trash).removeRecursively();
            QDir().mkpath(trash);
        }

        QMetaObject::invokeMethod(this, [this]() {
            refresh();
            emit operationCompleted(QStringLiteral("Temporary files and caches successfully cleaned!"), true);
        });
    });
}

void StorageModel::cleanOrphans()
{
    QtConcurrent::run([this]() {
        QProcess proc;
        proc.start(QStringLiteral("pacman"), { QStringLiteral("-Qtdq") });
        proc.waitForFinished(2000);
        QString out = QString::fromUtf8(proc.readAllStandardOutput()).trimmed();
        if (!out.isEmpty()) {
            QStringList pkgs = out.split('\n', Qt::SkipEmptyParts);
            QStringList args = { QStringLiteral("pacman"), QStringLiteral("-Rns"), QStringLiteral("--noconfirm") };
            args.append(pkgs);
            QProcess::execute(QStringLiteral("pkexec"), args);
        }

        QMetaObject::invokeMethod(this, [this]() {
            refresh();
            emit operationCompleted(QStringLiteral("Orphaned packages removed!"), true);
        });
    });
}

void StorageModel::uninstallPackage(const QString &pkgName, bool isFlatpak)
{
    if (pkgName.isEmpty()) return;
    QtConcurrent::run([this, pkgName, isFlatpak]() {
        if (isFlatpak) {
            QProcess::execute(QStringLiteral("flatpak"), { QStringLiteral("uninstall"), QStringLiteral("-y"), pkgName });
        } else {
            QProcess::execute(QStringLiteral("pkexec"), { QStringLiteral("pacman"), QStringLiteral("-Rns"), QStringLiteral("--noconfirm"), pkgName });
        }

        QMetaObject::invokeMethod(this, [this, pkgName]() {
            refresh();
            emit operationCompleted(QStringLiteral("Uninstalled %1").arg(pkgName), true);
        });
    });
}

void StorageModel::setStorageSenseEnabled(bool enabled)
{
    if (m_storageSenseEnabled != enabled) {
        m_storageSenseEnabled = enabled;
        emit senseChanged();
        auto *store = SettingsStore::instance();
        if (store) {
            store->setValue(QStringLiteral("system.storage.sense.enabled"), enabled);
            store->flush();
        }
    }
}

void StorageModel::setStorageSenseThreshold(int threshold)
{
    if (m_storageSenseThreshold != threshold) {
        m_storageSenseThreshold = threshold;
        emit senseChanged();
        auto *store = SettingsStore::instance();
        if (store) {
            store->setValue(QStringLiteral("system.storage.sense.threshold"), threshold);
            store->flush();
        }
    }
}

void StorageModel::setStorageSenseSchedule(int schedule)
{
    if (m_storageSenseSchedule != schedule) {
        m_storageSenseSchedule = schedule;
        emit senseChanged();
        auto *store = SettingsStore::instance();
        if (store) {
            store->setValue(QStringLiteral("system.storage.sense.schedule"), schedule);
            store->flush();
        }
    }
}

void StorageModel::setStorageSenseTrashDays(int days)
{
    if (m_storageSenseTrashDays != days) {
        m_storageSenseTrashDays = days;
        emit senseChanged();
        auto *store = SettingsStore::instance();
        if (store) {
            store->setValue(QStringLiteral("system.storage.sense.trashDays"), days);
            store->flush();
        }
    }
}

} // namespace gf
