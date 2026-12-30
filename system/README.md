# Optional System-Level Fixes

These templates are **not** installed automatically because they target specific hardware (notably Realtek `rtw89_8852be` Wi-Fi cards).

## Realtek `rtw89` Wi-Fi latency / spike fixes

Disables power save, PCIe ASPM L1/L1ss, CLKREQ, and background MAC randomization scans that can trigger 100ms+ latency spikes:

```bash
sudo install -Dm644 system/etc/modprobe.d/rtw89.conf /etc/modprobe.d/rtw89.conf
sudo install -Dm644 system/etc/NetworkManager/conf.d/default-wifi-powersave-off.conf /etc/NetworkManager/conf.d/default-wifi-powersave-off.conf
sudo install -Dm644 system/etc/NetworkManager/conf.d/30-mac-randomization.conf /etc/NetworkManager/conf.d/30-mac-randomization.conf
sudo systemctl reload NetworkManager
```

Reboot (or reload `rtw89_8852be` / `rtw89_pci` / `rtw89_core`) for the modprobe options to take effect.

Note: `config/quickshell/quasar/services/NetworkService.qml` also disables periodic 15s background Wi-Fi scanning and stops native continuous scanning 4.5s after an on-demand scan.
