#include "NetworkModel.h"
#include <QDebug>
#include <QRegularExpression>
#include <QFile>
#include <QCoreApplication>

namespace gf {

static NetworkModel *s_nmInstance = nullptr;

NetworkModel::NetworkModel(QObject *parent)
    : QAbstractListModel(parent)
{
    s_nmInstance = this;
    queryWifiRadio();
    refresh();
    refreshWired();
    refreshVpn();
}

NetworkModel *NetworkModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

NetworkModel *NetworkModel::global()
{
    if (!s_nmInstance)
        s_nmInstance = new NetworkModel();
    return s_nmInstance;
}

int NetworkModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid()) return 0;
    return m_networks.size();
}

QVariant NetworkModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_networks.size())
        return QVariant();

    const auto &n = m_networks[index.row()];
    switch (role) {
    case SsidRole: return n.ssid;
    case SecurityRole: return n.security;
    case SignalRole: return n.signal;
    case ActiveRole: return n.active;
    }
    return QVariant();
}

QHash<int, QByteArray> NetworkModel::roleNames() const
{
    return {
        {SsidRole, "ssid"},
        {SecurityRole, "security"},
        {SignalRole, "signal"},
        {ActiveRole, "active"}
    };
}

void NetworkModel::setScanning(bool scanning)
{
    if (m_scanning != scanning) {
        m_scanning = scanning;
        emit scanningChanged();
    }
}

void NetworkModel::queryWifiRadio()
{
    QProcess proc;
    proc.start(QStringLiteral("nmcli"), {QStringLiteral("radio"), QStringLiteral("wifi")});
    if (proc.waitForFinished(1000)) {
        const QString out = QString::fromUtf8(proc.readAllStandardOutput()).trimmed();
        m_wifiEnabled = (out == QLatin1String("enabled"));
        emit wifiEnabledChanged();
    }
}

void NetworkModel::setWifiEnabled(bool enabled)
{
    QProcess::execute(QStringLiteral("nmcli"), {QStringLiteral("radio"), QStringLiteral("wifi"), enabled ? QStringLiteral("on") : QStringLiteral("off")});
    m_wifiEnabled = enabled;
    emit wifiEnabledChanged();
    if (enabled) {
        refresh();
    } else {
        beginResetModel();
        m_networks.clear();
        m_activeSsid.clear();
        endResetModel();
        emit activeSsidChanged();
        emit changed();
    }
}

// I5: Kill switch is NOT a stored bool — it enforces real nftables rules.
// The quasar-killswitch chain blocks all non-VPN output when active.
// State is always derived from ruleset query, never from m_vpnKillSwitch alone.
void NetworkModel::setVpnKillSwitch(bool enabled)
{
    if (enabled) {
        const QString iface = detectVpnInterface();
        if (iface.isEmpty()) {
            emit killSwitchResult(false, QStringLiteral("No VPN interface detected. Connect a VPN first."));
            return;
        }
        applyKillSwitch(iface);
    } else {
        removeKillSwitch();
    }
}

// Detect VPN interface: prefer active NM connection device, fall back to ip link pattern
QString NetworkModel::detectVpnInterface() const
{
    // First: check active NM VPN connections for a device name
    for (const QVariant &v : m_vpnConnections) {
        const QString dev = v.toMap().value(QStringLiteral("device")).toString().trimmed();
        if (!dev.isEmpty() && dev != QStringLiteral("--"))
            return dev;
    }

    // Fallback: scan ip link for tun/wg/vpn interfaces that are UP
    QProcess proc;
    proc.start(QStringLiteral("ip"), {QStringLiteral("-o"), QStringLiteral("link"), QStringLiteral("show"), QStringLiteral("up")});
    if (!proc.waitForFinished(1000)) return {};
    const QString out = QString::fromUtf8(proc.readAllStandardOutput());
    static const QRegularExpression rx(QStringLiteral(R"(\d+:\s+((?:tun|wg|vpn|outline-tun)[^\s@:]+))"));
    const auto m = rx.match(out);
    if (m.hasMatch()) return m.captured(1);
    return {};
}

// Apply: create table/chain quasar-killswitch, flush, add DROP rule for non-VPN output
void NetworkModel::applyKillSwitch(const QString &vpnIface)
{
    // Atomically load the ruleset via nft -f (a script) through pkexec.
    // This creates table ip quasar_ks with chain output that drops
    // all traffic NOT going through vpnIface, but allows lo + LAN (RFC1918).
    const QString nftScript = QStringLiteral(
        "table ip quasar_ks {\n"
        "    chain output {\n"
        "        type filter hook output priority mangle - 1; policy accept;\n"
        "        oifname \"%1\" accept\n"
        "        oifname \"lo\" accept\n"
        "        ip daddr 10.0.0.0/8 accept\n"
        "        ip daddr 172.16.0.0/12 accept\n"
        "        ip daddr 192.168.0.0/16 accept\n"
        "        drop\n"
        "    }\n"
        "}\n"
    ).arg(vpnIface);

    // Write to a temp file (readable by root), then pass to nft -f
    const QString tmpPath = QStringLiteral("/tmp/quasar_ks_%1.nft").arg(QCoreApplication::applicationPid());
    {
        QFile f(tmpPath);
        if (!f.open(QIODevice::WriteOnly | QIODevice::Text)) {
            emit killSwitchResult(false, QStringLiteral("Failed to write nft script"));
            return;
        }
        f.write(nftScript.toUtf8());
    }

    // First flush any existing quasar_ks table (ignore errors if table doesn't exist)
    QProcess::execute(QStringLiteral("pkexec"),
        {QStringLiteral("nft"), QStringLiteral("delete"), QStringLiteral("table"),
         QStringLiteral("ip"), QStringLiteral("quasar_ks")});

    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc, tmpPath](int exitCode, QProcess::ExitStatus) {
        QFile::remove(tmpPath);
        const bool ok = (exitCode == 0);
        if (ok) {
            m_vpnKillSwitch = true;
            emit vpnKillSwitchChanged();
            refreshKillSwitchState(); // I5: re-derive from ruleset
        }
        emit killSwitchResult(ok, ok
            ? QStringLiteral("Kill switch enabled")
            : QStringLiteral("Failed to apply nftables kill switch rules"));
        proc->deleteLater();
    });
    proc->start(QStringLiteral("pkexec"), {QStringLiteral("nft"), QStringLiteral("-f"), tmpPath});
}

// Remove: delete the quasar_ks table entirely
void NetworkModel::removeKillSwitch()
{
    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc](int exitCode, QProcess::ExitStatus) {
        const bool ok = (exitCode == 0);
        if (ok) {
            m_vpnKillSwitch = false;
            emit vpnKillSwitchChanged();
        }
        refreshKillSwitchState(); // I5: always re-derive
        emit killSwitchResult(ok, ok
            ? QStringLiteral("Kill switch disabled")
            : QStringLiteral("Failed to remove kill switch rules (may already be inactive)"));
        proc->deleteLater();
    });
    proc->start(QStringLiteral("pkexec"),
        {QStringLiteral("nft"), QStringLiteral("delete"), QStringLiteral("table"),
         QStringLiteral("ip"), QStringLiteral("quasar_ks")});
}

// I5: Query actual nftables ruleset — killSwitchActive reflects reality, not stored bool
void NetworkModel::refreshKillSwitchState()
{
    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc](int, QProcess::ExitStatus) {
        const QString out = QString::fromUtf8(proc->readAllStandardOutput());
        // The chain is present iff the table exists with our expected chain name
        const bool active = out.contains(QStringLiteral("quasar_ks"));
        if (m_killSwitchActive != active) {
            m_killSwitchActive = active;
            emit killSwitchActiveChanged();
        }

        // Also extract the VPN interface from the ruleset if possible
        // Note: use custom raw-string delimiter "rx" to avoid )" collision inside pattern
        static const QRegularExpression rx(QLatin1String("oifname\\s+\"([^\"]+)\"\\s+accept"));

        const auto m = rx.match(out);
        if (m.hasMatch()) {
            const QString iface = m.captured(1);
            if (iface != QLatin1String("lo") && m_vpnInterface != iface) {
                m_vpnInterface = iface;
                emit vpnInterfaceChanged();
            }
        }
        proc->deleteLater();
    });
    proc->start(QStringLiteral("nft"), {QStringLiteral("list"), QStringLiteral("ruleset")});
}


void NetworkModel::refresh()
{
    if (m_scanning) return;
    setScanning(true);
    
    QProcess *process = new QProcess(this);
    connect(process, &QProcess::finished, this, [this, process](int exitCode, QProcess::ExitStatus status) {
        if (status == QProcess::NormalExit && exitCode == 0) {
            parseNmcli(process->readAllStandardOutput());
        }
        setScanning(false);
        process->deleteLater();
    });
    process->start(QStringLiteral("nmcli"), {QStringLiteral("--rescan"), QStringLiteral("yes"), QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("SSID,SECURITY,SIGNAL,ACTIVE"), QStringLiteral("dev"), QStringLiteral("wifi")});
}

void NetworkModel::parseNmcli(const QByteArray &data)
{
    beginResetModel();
    m_networks.clear();
    QString curActive;
    
    const QList<QByteArray> lines = data.split('\n');
    for (const QByteArray &line : lines) {
        if (line.trimmed().isEmpty()) continue;
        
        const QList<QByteArray> parts = line.split(':');
        if (parts.size() >= 4) {
            WifiNetwork n;
            n.ssid = QString::fromUtf8(parts[0]);
            if (n.ssid.isEmpty()) continue;
            
            n.security = QString::fromUtf8(parts[1]);
            n.signal = parts[2].toInt();
            n.active = (parts[3] == "yes");
            if (n.active) curActive = n.ssid;
            
            bool found = false;
            for (auto &existing : m_networks) {
                if (existing.ssid == n.ssid) {
                    found = true;
                    if (n.signal > existing.signal) existing.signal = n.signal;
                    if (n.active) existing.active = true;
                    break;
                }
            }
            if (!found) {
                m_networks.append(n);
            }
        }
    }
    endResetModel();
    m_activeSsid = curActive;
    emit activeSsidChanged();
    emit changed();
}

void NetworkModel::refreshWired()
{
    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc](int, QProcess::ExitStatus) {
        parseWired(proc->readAllStandardOutput());
        proc->deleteLater();
    });
    proc->start(QStringLiteral("nmcli"), {QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("DEVICE,TYPE,STATE,CONNECTION"), QStringLiteral("device"), QStringLiteral("status")});
}

void NetworkModel::parseWired(const QByteArray &data)
{
    QVariantList list;
    const QList<QByteArray> lines = data.split('\n');
    for (const QByteArray &line : lines) {
        const QList<QByteArray> parts = line.split(':');
        if (parts.size() >= 4) {
            const QString dev = QString::fromUtf8(parts[0]);
            const QString type = QString::fromUtf8(parts[1]);
            const QString state = QString::fromUtf8(parts[2]);
            const QString conn = QString::fromUtf8(parts[3]);

            if (type == QLatin1String("ethernet")) {
                QVariantMap m;
                m[QStringLiteral("device")] = dev;
                m[QStringLiteral("state")] = state;
                m[QStringLiteral("connected")] = (state == QLatin1String("connected"));
                m[QStringLiteral("connection")] = conn;
                list.append(m);
            }
        }
    }
    m_wiredInterfaces = list;
    emit wiredInterfacesChanged();
}

void NetworkModel::refreshVpn()
{
    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc](int, QProcess::ExitStatus) {
        parseVpn(proc->readAllStandardOutput());
        proc->deleteLater();
    });
    proc->start(QStringLiteral("nmcli"), {QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("NAME,TYPE,DEVICE"), QStringLiteral("connection"), QStringLiteral("show"), QStringLiteral("--active")});
}

void NetworkModel::parseVpn(const QByteArray &data)
{
    QVariantList list;
    bool hasVpn = false;
    const QList<QByteArray> lines = data.split('\n');
    for (const QByteArray &line : lines) {
        const QList<QByteArray> parts = line.split(':');
        if (parts.size() >= 3) {
            const QString name = QString::fromUtf8(parts[0]);
            const QString type = QString::fromUtf8(parts[1]);
            const QString dev = QString::fromUtf8(parts[2]);

            if (type.contains(QLatin1String("vpn")) || type.contains(QLatin1String("wireguard"))) {
                QVariantMap m;
                m[QStringLiteral("name")] = name;
                m[QStringLiteral("type")] = type;
                m[QStringLiteral("device")] = dev;
                m[QStringLiteral("active")] = true;
                hasVpn = true;
                list.append(m);
            }
        }
    }
    m_vpnConnections = list;
    m_hasActiveVpn = hasVpn;
    emit vpnConnectionsChanged();
    emit hasActiveVpnChanged();
}

void NetworkModel::toggleVpn(const QString &name, bool activate)
{
    QProcess::execute(QStringLiteral("nmcli"), {QStringLiteral("connection"), activate ? QStringLiteral("up") : QStringLiteral("down"), name});
    refreshVpn();
}

void NetworkModel::connectToNetwork(const QString &ssid, const QString &password)
{
    QProcess *process = new QProcess(this);
    connect(process, &QProcess::finished, this, [this, process, ssid](int exitCode, QProcess::ExitStatus status) {
        bool success = (status == QProcess::NormalExit && exitCode == 0);
        QString msg = QString::fromUtf8(process->readAllStandardError());
        if (msg.isEmpty()) msg = QString::fromUtf8(process->readAllStandardOutput());
        emit connectionResult(ssid, success, msg);
        refresh();
        process->deleteLater();
    });

    QStringList args = {"dev", "wifi", "connect", ssid};
    if (!password.isEmpty()) {
        args << "password" << password;
    }
    process->start("nmcli", args);
}

void NetworkModel::disconnectNetwork(const QString &ssid)
{
    QProcess::execute(QStringLiteral("nmcli"), {QStringLiteral("connection"), QStringLiteral("down"), QStringLiteral("id"), ssid});
    refresh();
}

void NetworkModel::refreshSavedNetworks()
{
    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc](int, QProcess::ExitStatus) {
        proc->deleteLater();

        QVariantList list;
        const QString out = QString::fromUtf8(proc->readAllStandardOutput());
        const QStringList lines = out.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
        for (const QString &line : lines) {
            // NAME:TYPE:AUTOCONNECT:ACTIVE, escaped by nmcli with backslashes.
            QStringList fields;
            QString field;
            for (int i = 0; i < line.size(); ++i) {
                if (line.at(i) == QLatin1Char('\\') && i + 1 < line.size()) {
                    field += line.at(++i);
                } else if (line.at(i) == QLatin1Char(':')) {
                    fields << field;
                    field.clear();
                } else {
                    field += line.at(i);
                }
            }
            fields << field;
            if (fields.size() < 4 || fields.at(1) != QLatin1String("802-11-wireless"))
                continue;

            list.append(QVariantMap{
                { QStringLiteral("name"), fields.at(0) },
                { QStringLiteral("autoconnect"), fields.at(2) == QLatin1String("yes") },
                { QStringLiteral("active"), fields.at(3) == QLatin1String("yes") },
            });
        }

        if (list != m_savedNetworks) {
            m_savedNetworks = list;
            emit savedNetworksChanged();
        }
    });
    proc->start(QStringLiteral("nmcli"), {QStringLiteral("-t"), QStringLiteral("-f"),
                                          QStringLiteral("NAME,TYPE,AUTOCONNECT,ACTIVE"),
                                          QStringLiteral("connection"), QStringLiteral("show")});
}

void NetworkModel::forgetNetwork(const QString &connectionName)
{
    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc, connectionName](int exitCode, QProcess::ExitStatus) {
        const bool ok = (exitCode == 0);
        QString message = QString::fromUtf8(proc->readAllStandardError()).trimmed();
        emit connectionResult(connectionName, ok,
                              ok ? tr("Removed the saved network “%1”").arg(connectionName)
                                 : (message.isEmpty() ? tr("Could not remove that network") : message));
        proc->deleteLater();
        refreshSavedNetworks();
        refresh();
    });
    proc->start(QStringLiteral("nmcli"), {QStringLiteral("connection"), QStringLiteral("delete"),
                                          QStringLiteral("id"), connectionName});
}

void NetworkModel::setAutoconnect(const QString &connectionName, bool enabled)
{
    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc, connectionName, enabled](int exitCode, QProcess::ExitStatus) {
        const bool ok = (exitCode == 0);
        if (!ok) {
            emit connectionResult(connectionName, false,
                                  tr("Could not change auto-connect for “%1”").arg(connectionName));
        }
        Q_UNUSED(enabled)
        proc->deleteLater();
        refreshSavedNetworks();
    });
    proc->start(QStringLiteral("nmcli"), {QStringLiteral("connection"), QStringLiteral("modify"),
                                          QStringLiteral("id"), connectionName,
                                          QStringLiteral("connection.autoconnect"),
                                          enabled ? QStringLiteral("yes") : QStringLiteral("no")});
}

void NetworkModel::connectToHidden(const QString &ssid, const QString &password)
{
    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc, ssid](int exitCode, QProcess::ExitStatus) {
        const bool ok = (exitCode == 0);
        QString message = QString::fromUtf8(proc->readAllStandardError()).trimmed();
        emit connectionResult(ssid, ok, ok ? tr("Connected to %1").arg(ssid)
                                           : (message.isEmpty() ? tr("Could not connect") : message));
        proc->deleteLater();
        refresh();
        refreshSavedNetworks();
    });

    QStringList args = {QStringLiteral("dev"), QStringLiteral("wifi"), QStringLiteral("connect"), ssid,
                        QStringLiteral("hidden"), QStringLiteral("yes")};
    if (!password.isEmpty())
        args << QStringLiteral("password") << password;
    proc->start(QStringLiteral("nmcli"), args);
}

QVariantMap NetworkModel::ipConfiguration(const QString &connectionName) const
{
    QProcess proc;
    proc.start(QStringLiteral("nmcli"), {QStringLiteral("-t"), QStringLiteral("-f"),
                                         QStringLiteral("ipv4.method,ipv4.addresses,ipv4.gateway,ipv4.dns,ipv6.method"),
                                         QStringLiteral("connection"), QStringLiteral("show"), connectionName});
    if (!proc.waitForFinished(1500))
        return {};

    QVariantMap out;
    const QStringList lines = QString::fromUtf8(proc.readAllStandardOutput())
                                  .split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    for (const QString &line : lines) {
        const int sep = line.indexOf(QLatin1Char(':'));
        if (sep <= 0)
            continue;
        const QString key = line.left(sep);
        const QString value = line.mid(sep + 1);
        if (key == QLatin1String("ipv4.method"))         out[QStringLiteral("ipv4Method")] = value;
        else if (key == QLatin1String("ipv4.addresses")) out[QStringLiteral("ipv4Address")] = value;
        else if (key == QLatin1String("ipv4.gateway"))   out[QStringLiteral("ipv4Gateway")] = value;
        else if (key == QLatin1String("ipv4.dns"))       out[QStringLiteral("ipv4Dns")] = value;
        else if (key == QLatin1String("ipv6.method"))    out[QStringLiteral("ipv6Method")] = value;
    }
    return out;
}

void NetworkModel::setIpv4Manual(const QString &connectionName, const QString &addressCidr,
                                 const QString &gateway, const QString &dns)
{
    if (addressCidr.isEmpty()) {
        emit connectionResult(connectionName, false, tr("Enter an address such as 192.168.1.50/24"));
        return;
    }

    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc, connectionName](int exitCode, QProcess::ExitStatus) {
        const bool ok = (exitCode == 0);
        QString message = QString::fromUtf8(proc->readAllStandardError()).trimmed();
        emit connectionResult(connectionName, ok,
                              ok ? tr("Static address applied to “%1”").arg(connectionName)
                                 : (message.isEmpty() ? tr("NetworkManager rejected the address") : message));
        proc->deleteLater();
        refreshWired();
    });

    QStringList args = {QStringLiteral("connection"), QStringLiteral("modify"),
                        QStringLiteral("id"), connectionName,
                        QStringLiteral("ipv4.method"), QStringLiteral("manual"),
                        QStringLiteral("ipv4.addresses"), addressCidr};
    if (!gateway.isEmpty())
        args << QStringLiteral("ipv4.gateway") << gateway;
    if (!dns.isEmpty())
        args << QStringLiteral("ipv4.dns") << dns;
    proc->start(QStringLiteral("nmcli"), args);
}

void NetworkModel::setIpv4Automatic(const QString &connectionName)
{
    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc, connectionName](int exitCode, QProcess::ExitStatus) {
        const bool ok = (exitCode == 0);
        emit connectionResult(connectionName, ok,
                              ok ? tr("“%1” gets its address automatically again").arg(connectionName)
                                 : tr("Could not switch to automatic addressing"));
        proc->deleteLater();
        refreshWired();
    });
    proc->start(QStringLiteral("nmcli"), {QStringLiteral("connection"), QStringLiteral("modify"),
                                          QStringLiteral("id"), connectionName,
                                          QStringLiteral("ipv4.method"), QStringLiteral("auto"),
                                          QStringLiteral("ipv4.addresses"), QString(),
                                          QStringLiteral("ipv4.gateway"), QString(),
                                          QStringLiteral("ipv4.dns"), QString()});
}

} // namespace gf
