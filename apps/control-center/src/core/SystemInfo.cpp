#include "SystemInfo.h"

#include <QClipboard>
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QProcess>
#include <QRegularExpression>
#include <QStorageInfo>
#include <QSysInfo>
#include <QTextStream>
#include <QtConcurrent/QtConcurrent>

SystemInfo::SystemInfo(QObject *parent)
    : QObject(parent)
{
    scanGpus();
    refreshUptime();
    connect(&m_uptimeTimer, &QTimer::timeout, this, &SystemInfo::refreshUptime);
    m_uptimeTimer.start(30000); // 30 seconds
}

QString SystemInfo::userName() const
{
    const QString user = qEnvironmentVariable("USER");
    return user.isEmpty() ? QStringLiteral("user") : user;
}

QString SystemInfo::hostName() const { return QSysInfo::machineHostName(); }
QString SystemInfo::distro() const { return QSysInfo::prettyProductName(); }
QString SystemInfo::kernel() const { return QSysInfo::kernelType() + QLatin1Char(' ') + QSysInfo::kernelVersion(); }

QString SystemInfo::session() const
{
    const QString type = qEnvironmentVariable("XDG_SESSION_TYPE", QStringLiteral("wayland"));
    const QString desktop = qEnvironmentVariable("XDG_CURRENT_DESKTOP", QStringLiteral("Hyprland"));
    return desktop + QStringLiteral(" (") + type + QStringLiteral(")");
}

QString SystemInfo::shellVersion() const { return QStringLiteral("0.1.0-rolling"); }

QString SystemInfo::cpuModel() const
{
    QProcess proc;
    proc.start(QStringLiteral("lscpu"));
    if (proc.waitForFinished(1000)) {
        QString out = QString::fromUtf8(proc.readAllStandardOutput());
        for (const QString &line : out.split('\n')) {
            if (line.startsWith(QStringLiteral("Model name:"))) {
                QString name = line.section(':', 1).trimmed();
                if (!name.isEmpty()) return name;
            }
        }
    }

    QFile file(QStringLiteral("/proc/cpuinfo"));
    if (file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        QString text = QString::fromUtf8(file.readAll());
        for (const QString &line : text.split('\n')) {
            if (line.contains(QStringLiteral("model name"))) {
                int idx = line.indexOf(QLatin1Char(':'));
                if (idx != -1) {
                    QString name = line.mid(idx + 1).trimmed();
                    if (!name.isEmpty()) return name;
                }
            }
        }
    }
    return QSysInfo::currentCpuArchitecture() + QStringLiteral(" Processor");
}

QString SystemInfo::ramAmount() const
{
    QFile file(QStringLiteral("/proc/meminfo"));
    if (file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        // /proc/meminfo reports size 0, so QTextStream::atEnd() returns true immediately.
        const QByteArray data = file.readAll();
        for (const QByteArray &rawLine : data.split('\n')) {
            if (rawLine.startsWith("MemTotal:")) {
                const QString line = QString::fromLatin1(rawLine);
                const QStringList parts = line.split(QLatin1Char(' '), Qt::SkipEmptyParts);
                if (parts.size() >= 2) {
                    double kb = parts[1].toDouble();
                    double gb = kb / (1024.0 * 1024.0);
                    return QString::asprintf("%.1f GB RAM", gb);
                }
            }
        }
    }
    return QStringLiteral("Unknown RAM");
}

void SystemInfo::scanGpus()
{
    QVariantList list;

    // 1. Check NVIDIA discrete GPU via nvidia-smi if available
    QProcess nvProc;
    nvProc.start(QStringLiteral("nvidia-smi"), { QStringLiteral("--query-gpu=name,memory.total"), QStringLiteral("--format=csv,noheader,nounits") });
    if (nvProc.waitForFinished(1000) && nvProc.exitCode() == 0) {
        QString nvOut = QString::fromUtf8(nvProc.readAllStandardOutput()).trimmed();
        QStringList nvLines = nvOut.split('\n', Qt::SkipEmptyParts);
        for (const QString &l : nvLines) {
            QStringList parts = l.split(',', Qt::SkipEmptyParts);
            if (parts.size() >= 2) {
                QString name = parts[0].trimmed();
                double vramMb = parts[1].trimmed().toDouble();
                QVariantMap gpu;
                gpu[QStringLiteral("name")] = name;
                gpu[QStringLiteral("vram")] = QString::asprintf("%.1f GB Dedicated GDDR", vramMb / 1024.0);
                gpu[QStringLiteral("isDiscrete")] = true;
                list.append(gpu);
            }
        }
    }

    // 2. Scan PCI controllers for Intel, AMD, and other GPUs
    QProcess proc;
    proc.start(QStringLiteral("lspci"), { QStringLiteral("-vnn") });
    if (proc.waitForFinished(1500)) {
        QString out = QString::fromUtf8(proc.readAllStandardOutput());
        QStringList chunks = out.split(QStringLiteral("\n\n"), Qt::SkipEmptyParts);
        for (const QString &chunk : chunks) {
            if (chunk.contains(QStringLiteral("VGA compatible controller")) || 
                chunk.contains(QStringLiteral("3D controller")) || 
                chunk.contains(QStringLiteral("Display controller"))) 
            {
                QStringList lines = chunk.split('\n');
                QString firstLine = lines.value(0);
                QString rawName = firstLine.section(':', 2).trimmed();
                
                // Skip if this is the NVIDIA GPU we already captured with exact VRAM from nvidia-smi
                if (firstLine.contains(QStringLiteral("NVIDIA"), Qt::CaseInsensitive) && !list.isEmpty()) {
                    continue;
                }

                // Clean name format: extract bracketed product name or clean vendor string
                QString cleanName = rawName;
                static const QRegularExpression bracketRegex(QStringLiteral("\\[(.*?)\\]"));
                auto match = bracketRegex.match(rawName);
                if (match.hasMatch()) {
                    QString inside = match.captured(1);
                    if (rawName.contains(QStringLiteral("Intel"), Qt::CaseInsensitive)) {
                        cleanName = QStringLiteral("Intel ") + inside;
                    } else if (rawName.contains(QStringLiteral("AMD"), Qt::CaseInsensitive) || rawName.contains(QStringLiteral("Advanced Micro Devices"), Qt::CaseInsensitive)) {
                        cleanName = QStringLiteral("AMD Radeon ") + inside;
                    } else {
                        cleanName = inside;
                    }
                }

                // Determine VRAM capacity or shared system memory
                qint64 maxVramBytes = 0;
                for (const QString &l : lines) {
                    if (l.contains(QStringLiteral("Memory at")) && l.contains(QStringLiteral("size="))) {
                        static const QRegularExpression sizeRegex(QStringLiteral("size=(\\d+)([KMG])"));
                        auto szMatch = sizeRegex.match(l);
                        if (szMatch.hasMatch()) {
                            qint64 num = szMatch.captured(1).toLongLong();
                            QString unit = szMatch.captured(2);
                            qint64 mult = (unit == QStringLiteral("K")) ? 1024 : ((unit == QStringLiteral("M")) ? 1024 * 1024 : 1024LL * 1024LL * 1024LL);
                            maxVramBytes = qMax(maxVramBytes, num * mult);
                        }
                    }
                }

                QString vramStr;
                bool isIntegrated = firstLine.contains(QStringLiteral("Intel"), Qt::CaseInsensitive) || firstLine.contains(QStringLiteral("Integrated"), Qt::CaseInsensitive);
                
                if (maxVramBytes >= 1024LL * 1024LL * 1024LL) {
                    vramStr = QString::asprintf("%.1f GB Dedicated VRAM", static_cast<double>(maxVramBytes) / (1024.0 * 1024.0 * 1024.0));
                } else if (isIntegrated) {
                    vramStr = QStringLiteral("Dynamic Shared VRAM (System RAM)");
                } else if (maxVramBytes > 0) {
                    vramStr = QString::asprintf("%lld MB Dedicated VRAM", maxVramBytes / (1024 * 1024));
                } else {
                    vramStr = QStringLiteral("System Unified Memory");
                }

                QVariantMap gpu;
                gpu[QStringLiteral("name")] = cleanName;
                gpu[QStringLiteral("vram")] = vramStr;
                gpu[QStringLiteral("isDiscrete")] = !isIntegrated;
                list.append(gpu);
            }
        }
    }

    if (list.isEmpty()) {
        QVariantMap fallback;
        fallback[QStringLiteral("name")] = QStringLiteral("Standard Display Controller");
        fallback[QStringLiteral("vram")] = QStringLiteral("Unified Memory");
        fallback[QStringLiteral("isDiscrete")] = false;
        list.append(fallback);
    }

    m_gpuList = list;
    emit gpusChanged();
}

QString SystemInfo::gpuModel() const
{
    if (!m_gpuList.isEmpty()) {
        QVariantMap first = m_gpuList.first().toMap();
        return first.value(QStringLiteral("name")).toString() + QStringLiteral(" • ") + first.value(QStringLiteral("vram")).toString();
    }
    return QStringLiteral("Graphics Adapter");
}

QString SystemInfo::chassisType() const
{
    QFile file(QStringLiteral("/sys/class/dmi/id/chassis_type"));
    if (file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        int code = QString::fromUtf8(file.readAll()).trimmed().toInt();
        switch (code) {
            case 3: case 4: case 5: case 6: case 7: return QStringLiteral("Desktop PC");
            case 8: case 9: case 10: case 14: return QStringLiteral("Laptop");
            case 11: return QStringLiteral("Handheld");
            case 17: case 23: return QStringLiteral("Server / Workstation");
            case 30: case 31: case 32: return QStringLiteral("Tablet / Convertible");
            default: break;
        }
    }
    return QStringLiteral("Computer");
}

QString SystemInfo::deviceModel() const
{
    // Check if running in a virtual machine
    QFile sysVendorFile(QStringLiteral("/sys/class/dmi/id/sys_vendor"));
    if (sysVendorFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        QString v = QString::fromUtf8(sysVendorFile.readAll()).trimmed();
        if (v.contains(QStringLiteral("QEMU"), Qt::CaseInsensitive) || v.contains(QStringLiteral("KVM"), Qt::CaseInsensitive) || v.contains(QStringLiteral("VMware"), Qt::CaseInsensitive) || v.contains(QStringLiteral("VirtualBox"), Qt::CaseInsensitive)) {
            return QStringLiteral("Virtual Machine (%1)").arg(v);
        }
    }

    // 1. Try reading product_name (standard on laptops and OEM prebuilts)
    QFile file(QStringLiteral("/sys/class/dmi/id/product_name"));
    if (file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        QString name = QString::fromUtf8(file.readAll()).trimmed();
        if (!name.isEmpty() && 
            name != QStringLiteral("System Product Name") && 
            name != QStringLiteral("To be filled by O.E.M.") && 
            name != QStringLiteral("Default string") && 
            name != QStringLiteral("None")) 
        {
            return name;
        }
    }

    // 2. If it's a custom-built desktop PC, read the motherboard model (board_name)
    QFile boardFile(QStringLiteral("/sys/class/dmi/id/board_name"));
    if (boardFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        QString bName = QString::fromUtf8(boardFile.readAll()).trimmed();
        if (!bName.isEmpty() && bName != QStringLiteral("Default string")) {
            return QStringLiteral("Desktop PC (Motherboard: %1)").arg(bName);
        }
    }

    return chassisType();
}

QString SystemInfo::deviceVendor() const
{
    // 1. Try sys_vendor
    QFile file(QStringLiteral("/sys/class/dmi/id/sys_vendor"));
    if (file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        QString vendor = QString::fromUtf8(file.readAll()).trimmed();
        if (!vendor.isEmpty() && 
            vendor != QStringLiteral("System manufacturer") && 
            vendor != QStringLiteral("To be filled by O.E.M.") && 
            vendor != QStringLiteral("Default string")) 
        {
            return vendor;
        }
    }

    // 2. Fall back to motherboard board_vendor (e.g. ASUS, MSI, Gigabyte, ASRock)
    QFile bVendorFile(QStringLiteral("/sys/class/dmi/id/board_vendor"));
    if (bVendorFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        QString bVendor = QString::fromUtf8(bVendorFile.readAll()).trimmed();
        if (!bVendor.isEmpty() && bVendor != QStringLiteral("Default string")) {
            return bVendor;
        }
    }

    return QStringLiteral("Custom Build");
}

QString SystemInfo::biosVersion() const
{
    QFile file(QStringLiteral("/sys/class/dmi/id/bios_version"));
    if (file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        QString b = QString::fromUtf8(file.readAll()).trimmed();
        if (!b.isEmpty() && b != QStringLiteral("Default string")) return b;
    }
    return QStringLiteral("UEFI BIOS");
}

QString SystemInfo::uptime() const
{
    return m_uptimeStr;
}

void SystemInfo::refreshUptime()
{
    QFile file(QStringLiteral("/proc/uptime"));
    if (file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        QTextStream in(&file);
        QString line = in.readLine();
        double sec = line.section(' ', 0, 0).toDouble();
        int hours = static_cast<int>(sec) / 3600;
        int mins = (static_cast<int>(sec) % 3600) / 60;
        if (hours > 0) {
            m_uptimeStr = QStringLiteral("%1 hours, %2 mins").arg(hours).arg(mins);
        } else {
            m_uptimeStr = QStringLiteral("%1 minutes").arg(mins);
        }
        emit uptimeChanged();
    }
}

void SystemInfo::checkUpdates()
{
    m_isCheckingUpdates = true;
    emit updatesChanged();

    QtConcurrent::run([this]() {
        int pacmanCount = 0;
        int aurCount = 0;
        int flatpakCount = 0;

        // 1. Check official Pacman updates via checkupdates
        QProcess procPac;
        procPac.start(QStringLiteral("checkupdates"));
        if (procPac.waitForFinished(8000) && procPac.exitCode() == 0) {
            QString out = QString::fromUtf8(procPac.readAllStandardOutput()).trimmed();
            if (!out.isEmpty()) pacmanCount = out.split('\n', Qt::SkipEmptyParts).size();
        }

        // 2. Check AUR helper updates (yay or paru)
        QProcess procAur;
        if (QFile::exists(QStringLiteral("/usr/bin/yay"))) {
            procAur.start(QStringLiteral("yay"), { QStringLiteral("-Qua") });
        } else if (QFile::exists(QStringLiteral("/usr/bin/paru"))) {
            procAur.start(QStringLiteral("paru"), { QStringLiteral("-Qua") });
        }
        if (procAur.program().length() > 0 && procAur.waitForFinished(10000) && procAur.exitCode() == 0) {
            QString outAur = QString::fromUtf8(procAur.readAllStandardOutput()).trimmed();
            if (!outAur.isEmpty()) aurCount = outAur.split('\n', Qt::SkipEmptyParts).size();
        }

        // 3. Check Flatpak updates
        if (QFile::exists(QStringLiteral("/usr/bin/flatpak"))) {
            QProcess procFlat;
            procFlat.start(QStringLiteral("flatpak"), { QStringLiteral("remote-ls"), QStringLiteral("--updates") });
            if (procFlat.waitForFinished(8000) && procFlat.exitCode() == 0) {
                QString outFlat = QString::fromUtf8(procFlat.readAllStandardOutput()).trimmed();
                if (!outFlat.isEmpty()) flatpakCount = outFlat.split('\n', Qt::SkipEmptyParts).size();
            }
        }

        int total = pacmanCount + aurCount + flatpakCount;
        QString summary;
        if (total == 0) {
            summary = QStringLiteral("System is up to date (Pacman, AUR, Flatpak)");
        } else {
            QStringList parts;
            if (pacmanCount > 0) parts.append(QStringLiteral("%1 Pacman").arg(pacmanCount));
            if (aurCount > 0) parts.append(QStringLiteral("%1 AUR").arg(aurCount));
            if (flatpakCount > 0) parts.append(QStringLiteral("%1 Flatpak").arg(flatpakCount));
            summary = QStringLiteral("%1 updates (%2)").arg(total).arg(parts.join(QStringLiteral(", ")));
        }

        QMetaObject::invokeMethod(this, [this, total, pacmanCount, aurCount, flatpakCount, summary]() {
            m_isCheckingUpdates = false;
            m_availableUpdatesCount = total;
            m_pacmanUpdatesCount = pacmanCount;
            m_aurUpdatesCount = aurCount;
            m_flatpakUpdatesCount = flatpakCount;
            m_updatesSummary = summary;
            emit updatesChanged();
            emit updateCheckFinished(summary, total);
        });
    });
}

void SystemInfo::performSystemUpgrade()
{
    QString program = QStringLiteral("kitty");
    QStringList args;
    args << QStringLiteral("--hold") << QStringLiteral("-e");
    if (QFile::exists(QStringLiteral("/usr/bin/yay"))) {
        args << QStringLiteral("yay") << QStringLiteral("-Syu");
    } else if (QFile::exists(QStringLiteral("/usr/bin/paru"))) {
        args << QStringLiteral("paru") << QStringLiteral("-Syu");
    } else {
        args << QStringLiteral("sudo") << QStringLiteral("pacman") << QStringLiteral("-Syu");
    }
    QProcess::startDetached(program, args);
}

QString SystemInfo::getFullSpecs() const
{
    QString specs = QStringLiteral("Device: ") + deviceVendor() + QStringLiteral(" ") + deviceModel() + QStringLiteral("\n") +
                    QStringLiteral("OS: ") + distro() + QStringLiteral("\n") +
                    QStringLiteral("Kernel: ") + kernel() + QStringLiteral("\n") +
                    QStringLiteral("Session: ") + session() + QStringLiteral("\n") +
                    QStringLiteral("CPU: ") + cpuModel() + QStringLiteral("\n") +
                    QStringLiteral("RAM: ") + ramAmount() + QStringLiteral("\n") +
                    QStringLiteral("GPU: ") + gpuModel() + QStringLiteral("\n") +
                    QStringLiteral("BIOS: ") + biosVersion() + QStringLiteral("\n") +
                    QStringLiteral("Uptime: ") + uptime() + QStringLiteral("\n") +
                    QStringLiteral("Desktop Shell: Quasar ") + shellVersion();
    return specs;
}

void SystemInfo::setHostName(const QString &newName)
{
    if (newName.isEmpty()) return;
    QtConcurrent::run([this, newName]() {
        QProcess::execute(QStringLiteral("pkexec"), { QStringLiteral("hostnamectl"), QStringLiteral("set-hostname"), newName });
        QMetaObject::invokeMethod(this, [this]() {
            emit hostNameChanged();
        });
    });
}

void SystemInfo::copyToClipboard(const QString &text)
{
    if (auto *cb = QGuiApplication::clipboard()) {
        cb->setText(text, QClipboard::Clipboard);
        cb->setText(text, QClipboard::Selection);
    }
    auto *proc = new QProcess(this);
    connect(proc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished), proc, &QObject::deleteLater);
    proc->start(QStringLiteral("wl-copy"), {});
    if (proc->waitForStarted(500)) {
        proc->write(text.toUtf8());
        proc->closeWriteChannel();
    }
}

void SystemInfo::cleanCache()
{
    const QString home = QDir::homePath();
    const QStringList cacheDirs = {
        home + QStringLiteral("/.cache/thumbnails"),
        home + QStringLiteral("/.cache/yay"),
    };
    int removed = 0;
    for (const auto &d : cacheDirs) {
        if (QDir(d).removeRecursively()) {
            QDir().mkpath(d);
            ++removed;
        }
    }
    emit cacheCleaned(QStringLiteral("Cleaned %1 cache directories").arg(removed));
}

void SystemInfo::setCursor(const QString &theme, int size)
{
    QProcess::execute(QStringLiteral("hyprctl"), { QStringLiteral("setcursor"), theme, QString::number(size) });
}

void SystemInfo::setMatugenAccent(const QString &hexColor)
{
    QProcess::execute(QStringLiteral("matugen"), { QStringLiteral("color"), QStringLiteral("hex"), hexColor });
}

QString SystemInfo::diskUsage() const
{
    const QStorageInfo storage(QDir::rootPath());
    if (storage.isValid() && storage.isReady()) {
        const double total = static_cast<double>(storage.bytesTotal()) / (1024 * 1024 * 1024);
        const double free = static_cast<double>(storage.bytesFree()) / (1024 * 1024 * 1024);
        const double used = total - free;
        return QString::asprintf("%.1f / %.1f GB", used, total);
    }
    return QStringLiteral("N/A");
}

double SystemInfo::diskTotalGb() const
{
    const QStorageInfo storage(QDir::rootPath());
    return storage.isValid() ? static_cast<double>(storage.bytesTotal()) / (1024 * 1024 * 1024) : 0;
}

double SystemInfo::diskFreeGb() const
{
    const QStorageInfo storage(QDir::rootPath());
    return storage.isValid() ? static_cast<double>(storage.bytesFree()) / (1024 * 1024 * 1024) : 0;
}

double SystemInfo::diskUsedGb() const
{
    return diskTotalGb() - diskFreeGb();
}

QString SystemInfo::wifiSsid() const
{
    QProcess proc;
    proc.start(QStringLiteral("nmcli"), { QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("active,ssid"), QStringLiteral("dev"), QStringLiteral("wifi") });
    proc.waitForFinished(1000);
    const QString out = QString::fromUtf8(proc.readAllStandardOutput());
    for (const auto &line : out.split(QLatin1Char('\n'))) {
        if (line.startsWith(QLatin1String("yes:"))) {
            return line.mid(4).trimmed();
        }
    }
    return QStringLiteral("Disconnected");
}
