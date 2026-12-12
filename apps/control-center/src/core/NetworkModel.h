#pragma once

#include <QAbstractListModel>
#include <QProcess>
#include <QTimer>
#include <QtQml/qqml.h>
#include <QVariantList>
#include <QVariantMap>

namespace gf {

struct WifiNetwork {
    QString ssid;
    QString security;
    int signal = 0;
    bool active = false;
};

class NetworkModel : public QAbstractListModel {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(bool scanning READ scanning NOTIFY scanningChanged)
    Q_PROPERTY(bool wifiEnabled READ wifiEnabled WRITE setWifiEnabled NOTIFY wifiEnabledChanged)
    Q_PROPERTY(QString activeSsid READ activeSsid NOTIFY activeSsidChanged)
    Q_PROPERTY(QVariantList wiredInterfaces READ wiredInterfaces NOTIFY wiredInterfacesChanged)
    /// Wi-Fi networks NetworkManager already has credentials for.
    Q_PROPERTY(QVariantList savedNetworks READ savedNetworks NOTIFY savedNetworksChanged)
    Q_PROPERTY(QVariantList vpnConnections READ vpnConnections NOTIFY vpnConnectionsChanged)
    Q_PROPERTY(bool vpnKillSwitch READ vpnKillSwitch WRITE setVpnKillSwitch NOTIFY vpnKillSwitchChanged)
    Q_PROPERTY(bool hasActiveVpn READ hasActiveVpn NOTIFY hasActiveVpnChanged)
    Q_PROPERTY(bool killSwitchActive READ killSwitchActive NOTIFY killSwitchActiveChanged)
    Q_PROPERTY(QString vpnInterface READ vpnInterface NOTIFY vpnInterfaceChanged)

public:
    enum Roles {
        SsidRole = Qt::UserRole + 1,
        SecurityRole,
        SignalRole,
        ActiveRole
    };

    explicit NetworkModel(QObject *parent = nullptr);

    static NetworkModel *create(QQmlEngine *, QJSEngine *);
    static NetworkModel *global();

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    bool scanning() const { return m_scanning; }
    bool wifiEnabled() const { return m_wifiEnabled; }
    void setWifiEnabled(bool enabled);

    QString activeSsid() const { return m_activeSsid; }
    QVariantList wiredInterfaces() const { return m_wiredInterfaces; }
    QVariantList vpnConnections() const { return m_vpnConnections; }
    bool vpnKillSwitch() const { return m_vpnKillSwitch; }
    void setVpnKillSwitch(bool enabled);
    bool hasActiveVpn() const { return m_hasActiveVpn; }
    bool killSwitchActive() const { return m_killSwitchActive; }
    QString vpnInterface() const { return m_vpnInterface; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void refreshWired();
    Q_INVOKABLE void refreshVpn();
    Q_INVOKABLE void connectToNetwork(const QString &ssid, const QString &password = QString());
    Q_INVOKABLE void disconnectNetwork(const QString &ssid);
    Q_INVOKABLE void toggleVpn(const QString &name, bool activate);
    Q_INVOKABLE void refreshKillSwitchState();

    QVariantList savedNetworks() const { return m_savedNetworks; }
    Q_INVOKABLE void refreshSavedNetworks();
    Q_INVOKABLE void forgetNetwork(const QString &connectionName);
    Q_INVOKABLE void setAutoconnect(const QString &connectionName, bool enabled);
    Q_INVOKABLE void connectToHidden(const QString &ssid, const QString &password);

    /// IPv4/IPv6 configuration of one NetworkManager connection.
    Q_INVOKABLE QVariantMap ipConfiguration(const QString &connectionName) const;
    Q_INVOKABLE void setIpv4Manual(const QString &connectionName, const QString &addressCidr,
                                   const QString &gateway, const QString &dns);
    Q_INVOKABLE void setIpv4Automatic(const QString &connectionName);

signals:
    void scanningChanged();
    void wifiEnabledChanged();
    void activeSsidChanged();
    void wiredInterfacesChanged();
    void savedNetworksChanged();
    void vpnConnectionsChanged();
    void vpnKillSwitchChanged();
    void hasActiveVpnChanged();
    void killSwitchActiveChanged();
    void vpnInterfaceChanged();
    void connectionResult(const QString &ssid, bool success, const QString &message);
    void killSwitchResult(bool success, const QString &message);
    void changed();

private:
    void queryWifiRadio();
    void parseNmcli(const QByteArray &data);
    void parseWired(const QByteArray &data);
    void parseVpn(const QByteArray &data);
    void setScanning(bool scanning);
    void applyKillSwitch(const QString &vpnIface);
    void removeKillSwitch();
    QString detectVpnInterface() const;

    QList<WifiNetwork> m_networks;
    bool m_scanning = false;
    bool m_wifiEnabled = true;
    QString m_activeSsid;
    QVariantList m_wiredInterfaces;
    QVariantList m_savedNetworks;
    QVariantList m_vpnConnections;
    bool m_vpnKillSwitch = false;
    bool m_hasActiveVpn = false;
    bool m_killSwitchActive = false;
    QString m_vpnInterface;
};

} // namespace gf
