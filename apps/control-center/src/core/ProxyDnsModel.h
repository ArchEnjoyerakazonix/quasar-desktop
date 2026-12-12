#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QString>
#include <QStringList>

namespace gf {

class SettingsStore;

/**
 * ProxyDnsModel — Manages:
 * 1. System proxy configuration (HTTP, HTTPS, SOCKS, No-Proxy)
 * 2. DNS servers and DNS-over-TLS (DoT) via systemd-resolved
 */
class ProxyDnsModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    // --- Proxy ---
    Q_PROPERTY(QString proxyMode READ proxyMode WRITE setProxyMode NOTIFY proxyModeChanged)
    Q_PROPERTY(QString httpProxy READ httpProxy WRITE setHttpProxy NOTIFY httpProxyChanged)
    Q_PROPERTY(QString httpsProxy READ httpsProxy WRITE setHttpsProxy NOTIFY httpsProxyChanged)
    Q_PROPERTY(QString noProxy READ noProxy WRITE setNoProxy NOTIFY noProxyChanged)

    // --- DNS ---
    Q_PROPERTY(QString dnsPreset READ dnsPreset WRITE setDnsPreset NOTIFY dnsPresetChanged)
    Q_PROPERTY(QString customDns READ customDns WRITE setCustomDns NOTIFY customDnsChanged)
    Q_PROPERTY(bool dnsOverTls READ dnsOverTls WRITE setDnsOverTls NOTIFY dnsOverTlsChanged)
    Q_PROPERTY(QString currentDnsServers READ currentDnsServers NOTIFY currentDnsServersChanged)

public:
    explicit ProxyDnsModel(QObject *parent = nullptr);

    static ProxyDnsModel *create(QQmlEngine *, QJSEngine *);
    static ProxyDnsModel *global();

    // Proxy
    QString proxyMode() const;
    void setProxyMode(const QString &mode);

    QString httpProxy() const;
    void setHttpProxy(const QString &proxy);

    QString httpsProxy() const;
    void setHttpsProxy(const QString &proxy);

    QString noProxy() const;
    void setNoProxy(const QString &no);

    // DNS
    QString dnsPreset() const;
    void setDnsPreset(const QString &preset);

    QString customDns() const;
    void setCustomDns(const QString &dns);

    bool dnsOverTls() const;
    void setDnsOverTls(bool enabled);

    QString currentDnsServers() const;

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void applyDns();
    Q_INVOKABLE void applyProxy();

signals:
    void proxyModeChanged();
    void httpProxyChanged();
    void httpsProxyChanged();
    void noProxyChanged();

    void dnsPresetChanged();
    void customDnsChanged();
    void dnsOverTlsChanged();
    void currentDnsServersChanged();

private:
    void queryResolvedStatus();
    void loadFromStore();

    SettingsStore *m_store = nullptr;
    QString m_currentDnsServers;
};

} // namespace gf
