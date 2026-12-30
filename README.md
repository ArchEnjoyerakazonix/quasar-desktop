# Quasar Desktop

A personal Hyprland and Quickshell desktop for Arch Linux, with a custom control center and an AI companion that lives on your desktop.
<img width="1917" height="1078" alt="image" src="https://github.com/user-attachments/assets/29134064-b661-4990-9fcf-cb7b14685b9b" />
<img width="1190" height="784" alt="image" src="https://github.com/user-attachments/assets/2c1b4c4c-637d-4de4-a6c0-38f8f8116b41" />
<img width="394" height="1078" alt="image" src="https://github.com/user-attachments/assets/5003b9d1-5f55-43fa-9ad9-5320526edab2" />
<img width="392" height="1077" alt="image" src="https://github.com/user-attachments/assets/7b95152d-a4d6-4e30-ac37-5a332e54c01a" />
<img width="391" height="1075" alt="image" src="https://github.com/user-attachments/assets/e9648872-603c-433c-a8df-7cd079342d48" />
<img width="381" height="1078" alt="image" src="https://github.com/user-attachments/assets/e8c6dca3-d8f8-4a35-bbae-f4ef45d58283" />
<img width="679" height="451" alt="image" src="https://github.com/user-attachments/assets/27e58bf7-aab2-4ba1-a602-6489aed8a723" />




Quasar brings desktop controls, chat, character avatars and integrations into one workspace. It is an early release: the installer and a graphical session have been tested in an Arch virtual machine, but different hardware and service providers still need testing.

## What's included

- **Desktop shell:** a bar, quick settings, notifications, workspace overview, media controls, and desktop customization.
- **AI companion:** selectable characters with animated states, chat, voice settings, and editable behavior and character profiles.
- **Models and integrations:** agent backends and direct OpenAI-compatible endpoints, including local Ollama. The plugin registry supports integrations such as MCP and n8n; individual providers and services need their own setup and credentials.
- **Wallpaper controls:** separate static, GIF, or video wallpapers for workspaces and monitors.
- **Desktop apps:** a launcher, control center, and session dialog.
- **Installer and recovery:** package installation, configuration backup, first-login guidance, and a restore tool.

Plugin entries and provider options are not a guarantee that the corresponding service is installed, authenticated, or available. The local text model is optional and does not provide voice by itself.

## Requirements

- An existing **Arch Linux** installation with a working network connection and `sudo`.
- Graphics drivers suitable for your hardware and enough free space to download packages and compile Qt applications.
- A Hyprland-compatible graphics/session setup. The included configuration uses Hyprland's Lua configuration; compatibility with other versions and distributions is not guaranteed.

The installer changes packages and replaces selected desktop configuration directories after backing them up. **Review the plan and keep an independent backup before installing on an existing desktop.** Package and system-service changes are not reverted by configuration recovery.

## Install

Download or clone this repository, open a terminal in its directory, and review the plan:

```bash
./install.sh --plan
```

Run the interactive installer:

```bash
./install.sh
```

It offers optional setup for a local AI model, NetworkManager and Bluetooth, and an SDDM graphical login. Existing display managers are retained. To enable these desktop services without prompts:

```bash
./install.sh --yes --full
```

To also install Ollama and download a local text model:

```bash
./install.sh --yes --full --local-model qwen2.5:1.5b
```

The model download needs additional bandwidth, storage, and memory. If an AI backend profile already exists, the installer keeps it; select the local model in the panel instead. See `./install.sh --help` for all options, including `--skip-packages` for systems where the listed packages are already installed.

Log in to a **Hyprland** session after installation. If you enabled SDDM, graphical login takes effect on the next boot. The first session displays a welcome notification with setup guidance. Cloud models, voice providers, external accounts and workflows must be connected separately.

## Status, backups and recovery

Run these commands from the repository directory:

```bash
./install.sh --status
./install.sh --list-backups
./install.sh --restore BACKUP_NAME --dry-run
./install.sh --restore BACKUP_NAME
```

The installer stores replaced configuration components and a manifest under `~/.local/state/quasar-installer/backups/`. Review the dry run before restoring. Restoration saves the current versions in a new backup, so the restoration itself can be undone. It does not undo package installation or system-service changes. Log out and back in after restoring.

If you no longer have the checkout, use the installed tools `~/.local/bin/quasar-check` and `~/.local/bin/quasar-restore --help` instead.

### Screen-sharing fallback

If the Hyprland screen-sharing picker does not appear, enable the optional GTK
picker after installing Quasar:

```bash
./install.sh --share-fallback on
```

Log out and back in to apply the change. To return to the original picker, run
`./install.sh --share-fallback off` and log in again. This mode uses shared
memory for capture; it can be slower than GPU-based capture. It requires the
installed `zenity` and `slurp` packages. The tool does not overwrite an
existing `hypr/xdph.conf` or remove a file that has been edited. If you already
maintain that file, configure the portal's `custom_picker_binary` to the
absolute path of `~/.local/bin/quasar-share-picker` and set `force_shm = 1`
inside its `screencopy` section yourself.

Choose the source carefully. In the tested Hyprland portal, a request limited
to a window can still offer the whole screen, and the custom picker does not
receive the application's requested source types. See [known issues](KNOWN_ISSUES.md).

## What has been tested

- Installation on a fresh Arch VM, including a build from a read-only source directory and a first Hyprland session.
- The `--full` setup in a VM, including SDDM login, and configuration backup, restore, and undo.
- A local Ollama model responding through the companion's direct-model adapter.
- Screenshot and file-chooser portal requests in a VM. The optional GTK screen
  picker produced PipeWire frames for a screen, an individual window and a
  selected region in a software-rendered VM.
- Installer and recovery tests, plus project-specific shell and application tests. Many shell tests inspect code or use simulations; they do not replace real hardware testing.

The standard Hyprland screen picker did not render in the software-rendered VM;
the opt-in fallback above worked for a whole-screen capture. It has not been
verified on other hardware or with every source type. The complete `--full`
installation combined with a fresh local-model download has not been repeated
end to end. See [KNOWN_ISSUES.md](KNOWN_ISSUES.md) for details and other limitations.

## Repository layout

| Path | Contents |
| --- | --- |
| `config/hypr/` | Hyprland configuration, bindings and wallpaper integration |
| `config/quickshell/quasar/` | Shell, panels and services |
| `config/quickshell/chibi-pet/` | Companion, voice code and bundled assets |
| `apps/` | Launcher, control center and session dialog |
| `data/` | Default avatars and optional companion services |
| `installer/` | Installation, deployment and recovery tests |

For a configuration-only copy, `./install.sh --check` and `./install.sh --install` retain the lower-level workflow; they do not install packages or applications. `./build-apps.sh` builds applications without installing them. See [RELEASE-CHECKLIST.md](RELEASE-CHECKLIST.md) for publication checks.

## License and credits

Original project code is available under the [MIT License](LICENSE). Third-party components and assets retain their own terms; see [NOTICE.md](NOTICE.md) and [RESOURCE-PROVENANCE.md](RESOURCE-PROVENANCE.md).
