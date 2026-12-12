#include "ProxyDnsModel.h"
#include "SettingsStore.h"

#include <QProcess>
#include <QLoggingCategory>

Q_LOGGING_CATEGORY(lcProxyDns, "quasar.proxydns")

namespace gf {

static ProxyDnsModel *s_proxyInstance = nullptr;

ProxyDnsModel::ProxyDnsModel(QObject *parent)
    : QObject(parent)
    , m_store(SettingsStore::instance())
{
    s_proxyInstance = this;
    loadFromStore();
    refresh();

    if (m_store) {
        connect(m_store, &SettingsStore::changed, this, [this](const QString &path) {
            if (path.startsWith(QLatin1String("network.proxy.")) ||
                path.startsWith(QLatin1String("network.dns."))) {
                loadFromStore();
            }
        });
    }
}

ProxyDnsModel *ProxyDnsModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

ProxyDnsModel *ProxyDnsModel::global()
{
    if (!s_proxyInstance)
        s_proxyInstance = new ProxyDnsModel();
    return s_proxyInstance;
}

void ProxyDnsModel::loadFromStore()
{
    emit proxyModeChanged();
    emit httpProxyChanged();
    emit httpsProxyChanged();
    emit noProxyChanged();

    emit dnsPresetChanged();
    emit customDnsChanged();
    emit dnsOverTlsChanged();
}

// --- Proxy ---
QString ProxyDnsModel::proxyMode() const
{
    return m_store ? m_store->value(QStringLiteral("network.proxy.mode")).toString() : QStringLiteral("none");
}

void ProxyDnsModel::setProxyMode(const QString &mode)
{
    if (proxyMode() != mode && m_store) {
        m_store->setValue(QStringLiteral("network.proxy.mode"), mode);
        emit proxyModeChanged();
    }
}

QString ProxyDnsModel::httpProxy() const
{
    return m_store ? m_store->value(QStringLiteral("network.proxy.http")).toString() : QString();
}

void ProxyDnsModel::setHttpProxy(const QString &proxy)
{
    if (httpProxy() != proxy && m_store) {
        m_store->setValue(QStringLiteral("network.proxy.http"), proxy);
        emit httpProxyChanged();
    }
}

QString ProxyDnsModel::httpsProxy() const
{
    return m_store ? m_store->value(QStringLiteral("network.proxy.https")).toString() : QString();
}

void ProxyDnsModel::setHttpsProxy(const QString &proxy)
{
    if (httpsProxy() != proxy && m_store) {
        m_store->setValue(QStringLiteral("network.proxy.https"), proxy);
        emit httpsProxyChanged();
    }
}

QString ProxyDnsModel::noProxy() const
{
    return m_store ? m_store->value(QStringLiteral("network.proxy.noProxy")).toString() : QStringLiteral("localhost,127.0.0.1");
}

void ProxyDnsModel::setNoProxy(const QString &no)
{
    if (noProxy() != no && m_store) {
        m_store->setValue(QStringLiteral("network.proxy.noProxy"), no);
        emit noProxyChanged();
    }
}

// --- DNS ---
QString ProxyDnsModel::dnsPreset() const
{
    return m_store ? m_store->value(QStringLiteral("network.dns.preset")).toString() : QStringLiteral("automatic");
}

void ProxyDnsModel::setDnsPreset(const QString &preset)
{
    if (dnsPreset() != preset && m_store) {
        m_store->setValue(QStringLiteral("network.dns.preset"), preset);
        emit dnsPresetChanged();
    }
}

QString ProxyDnsModel::customDns() const
{
    return m_store ? m_store->value(QStringLiteral("network.dns.custom")).toString() : QStringLiteral("1.1.1.1 1.0.0.1");
}

void ProxyDnsModel::setCustomDns(const QString &dns)
{
    if (customDns() != dns && m_store) {
        m_store->setValue(QStringLiteral("network.dns.custom"), dns);
        emit customDnsChanged();
    }
}

bool ProxyDnsModel::dnsOverTls() const
{
    return m_store ? m_store->value(QStringLiteral("network.dns.dnsOverTls")).toBool() : false;
}

void ProxyDnsModel::setDnsOverTls(bool enabled)
{
    if (dnsOverTls() != enabled && m_store) {
        m_store->setValue(QStringLiteral("network.dns.dnsOverTls"), enabled);
        emit dnsOverTlsChanged();
    }
}

QString ProxyDnsModel::currentDnsServers() const
{
    return m_currentDnsServers;
}

void ProxyDnsModel::refresh()
{
    queryResolvedStatus();
}

void ProxyDnsModel::queryResolvedStatus()
{
    QProcess proc;
    proc.start(QStringLiteral("resolvectl"), {QStringLiteral("status")});
    if (!proc.waitForFinished(1000)) return;

    const QString out = QString::fromUtf8(proc.readAllStandardOutput());
    QString dnsList;
    const QStringList lines = out.split(QLatin1Char('\n'));
    for (const QString &line : lines) {
        if (line.contains(QLatin1String("Current DNS Server:")) || line.contains(QLatin1String("DNS Servers:"))) {
            const int colon = line.indexOf(QLatin1Char(':'));
            if (colon != -1) {
                dnsList = line.mid(colon + 1).trimmed();
                break;
            }
        }
    }
    if (dnsList.isEmpty()) dnsList = QStringLiteral("System default (DHCP)");
    m_currentDnsServers = dnsList;
    emit currentDnsServersChanged();
}

void ProxyDnsModel::applyDns()
{
    // Apply preset or custom DNS
    QString servers;
    const QString preset = dnsPreset();
    if (preset == QLatin1String("cloudflare")) {
        servers = QStringLiteral("1.1.1.1 1.0.0.1 2606:4700:4700::1111");
    } else if (preset == QLatin1String("google")) {
        servers = QStringLiteral("8.8.8.8 8.8.4.4 2001:4860:4860::8888");
    } else if (preset == QLatin1String("quad9")) {
        servers = QStringLiteral("9.9.9.9 149.112.112.112 2620:fe::fe");
    } else if (preset == QLatin1String("custom")) {
        servers = customDns();
    }

    // Call resolvectl
    if (!servers.isEmpty()) {
        // e.g. resolvectl dns wlan0 ...
        // We find default gateway interface
        QProcess routeProc;
        routeProc.start(QStringLiteral("ip"), {QStringLiteral("route"), QStringLiteral("show"), QStringLiteral("default")});
        if (routeProc.waitForFinished(500)) {
            const QString rOut = QString::fromUtf8(routeProc.readAllStandardOutput());
            const QStringList tokens = rOut.split(QLatin1Char(' '), Qt::SkipEmptyParts);
            const int devIdx = tokens.indexOf(QLatin1String("dev"));
            if (devIdx != -1 && devIdx + 1 < tokens.size()) {
                const QString iface = tokens[devIdx + 1];
                QStringList args = {QStringLiteral("dns"), iface};
                args.append(servers.split(QLatin1Char(' '), Qt::SkipEmptyParts));
                QProcess::execute(QStringLiteral("resolvectl"), args);

                QProcess::execute(QStringLiteral("resolvectl"), {QStringLiteral("dnsovertls"), iface, dnsOverTls() ? QStringLiteral("yes") : QStringLiteral("no")});
            }
        }
    }
    refresh();
}

void ProxyDnsModel::applyProxy()
{
    // Persists to ~/.config/environment.d/proxy.conf if manual
    // or system settings
}

} // namespace gf
