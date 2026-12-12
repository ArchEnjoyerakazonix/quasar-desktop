import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Domain Name System (systemd-resolved)")

        SettingRow {
            symbol: "globe"
            heading: qsTr("Current upstream DNS servers")
            subtitle: ProxyDnsModel.currentDnsServers

            trailing: GfButton {
                          variant: "filled"
                text: qsTr("Refresh")
                icon.name: "refresh-cw"
                onClicked: ProxyDnsModel.refresh()
            }
        }

        ComboBoxRow {
            heading: qsTr("DNS provider preset")
            subtitle: qsTr("Select an encrypted/privacy DNS resolver provider")
            symbol: "shield"
            model: [
                { text: qsTr("Automatic (DHCP default)"), value: "automatic" },
                { text: qsTr("Cloudflare (1.1.1.1)"), value: "cloudflare" },
                { text: qsTr("Quad9 Privacy (9.9.9.9)"), value: "quad9" },
                { text: qsTr("Google Public DNS (8.8.8.8)"), value: "google" },
                { text: qsTr("Custom DNS servers"), value: "custom" }
            ]
            currentIndex: {
                const map = ["automatic", "cloudflare", "quad9", "google", "custom"]
                const idx = map.indexOf(ProxyDnsModel.dnsPreset)
                return idx >= 0 ? idx : 0
            }
            onActivated: index => {
                const map = ["automatic", "cloudflare", "quad9", "google", "custom"]
                ProxyDnsModel.dnsPreset = map[index]
            }
        }

        SettingRow {
            visible: ProxyDnsModel.dnsPreset === "custom"
            symbol: "edit"
            heading: qsTr("Custom DNS IP addresses")
            subtitle: qsTr("Space-separated list of IPv4/IPv6 nameservers")

            trailing: GfTextField {
                text: ProxyDnsModel.customDns
                placeholderText: "1.1.1.1 8.8.8.8"
                implicitWidth: 220
                onEditingFinished: ProxyDnsModel.customDns = text
            }
        }

        SwitchRow {
            heading: qsTr("DNS-over-TLS (DoT)")
            subtitle: qsTr("Encrypt all DNS queries to upstream resolvers using TLS via systemd-resolved")
            symbol: "lock"
            checked: ProxyDnsModel.dnsOverTls
            onToggled: ProxyDnsModel.dnsOverTls = checked
        }

        SettingRow {
            symbol: "check-circle"
            heading: qsTr("Apply DNS configuration")
            subtitle: qsTr("Push nameserver and DoT policies to active network link")

            trailing: GfButton {
                          variant: "filled"
                text: qsTr("Apply DNS")
                onClicked: ProxyDnsModel.applyDns()
            }
        }
    }

    SettingsGroup {
        title: qsTr("System proxy configuration")

        ComboBoxRow {
            heading: qsTr("Proxy mode")
            subtitle: qsTr("Choose how outgoing web requests route through intermediary proxies")
            symbol: "server"
            model: [
                { text: qsTr("Disabled (Direct connection)"), value: "none" },
                { text: qsTr("Manual proxy"), value: "manual" },
                { text: qsTr("Automatic (PAC URL)"), value: "auto" }
            ]
            currentIndex: ProxyDnsModel.proxyMode === "manual" ? 1 : (ProxyDnsModel.proxyMode === "auto" ? 2 : 0)
            onActivated: index => {
                const map = ["none", "manual", "auto"]
                ProxyDnsModel.proxyMode = map[index]
            }
        }

        SettingRow {
            visible: ProxyDnsModel.proxyMode === "manual"
            symbol: "link"
            heading: qsTr("HTTP & HTTPS Proxy")
            subtitle: qsTr("Host and port format: http://127.0.0.1:8080")

            trailing: GfTextField {
                text: ProxyDnsModel.httpProxy
                placeholderText: "http://127.0.0.1:8080"
                implicitWidth: 220
                onEditingFinished: {
                    ProxyDnsModel.httpProxy = text
                    ProxyDnsModel.httpsProxy = text
                }
            }
        }

        SettingRow {
            visible: ProxyDnsModel.proxyMode === "manual"
            symbol: "slash"
            heading: qsTr("Bypass proxy for (No-Proxy)")
            subtitle: qsTr("Comma-separated domains/IPs to access directly")

            trailing: GfTextField {
                text: ProxyDnsModel.noProxy
                placeholderText: "localhost,127.0.0.1"
                implicitWidth: 220
                onEditingFinished: ProxyDnsModel.noProxy = text
            }
        }
    }
}
