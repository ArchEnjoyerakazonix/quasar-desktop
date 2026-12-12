#!/usr/bin/env bash
set -euo pipefail
source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
mode=install
assume_yes=false
skip_packages=false
enable_services=false
enable_login=false
local_model=
while (($#)); do
    case "$1" in
        --plan) mode=plan ;;
        --yes) assume_yes=true ;;
        --skip-packages) skip_packages=true ;;
        --enable-services) enable_services=true ;;
        --enable-login) enable_login=true ;;
        --full) enable_services=true; enable_login=true ;;
        --local-model) shift; local_model=${1:?--local-model requires a model name} ;;
        -h|--help) printf 'Usage: %s [--plan] [--yes] [--skip-packages] [--enable-services] [--enable-login|--full] [--local-model MODEL]\n' "$0"; exit 0 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
    shift
done
if [[ -n "$local_model" && ! "$local_model" =~ ^[a-zA-Z0-9][a-zA-Z0-9._:/-]*$ ]]; then
    printf 'Invalid local model name.\n' >&2; exit 2
fi
if [[ $EUID -eq 0 ]]; then printf 'Run as the desktop user, not root. sudo is requested only for packages.\n' >&2; exit 1; fi
if [[ ! -r /etc/arch-release ]] || ! command -v pacman >/dev/null; then printf 'This installer requires Arch Linux with pacman.\n' >&2; exit 1; fi
if [[ -z ${HOME:-} || ! -d "$HOME" ]]; then printf 'HOME must be an existing user home.\n' >&2; exit 1; fi
if ! command -v sudo >/dev/null; then
    printf 'Preflight: sudo is missing; package installation needs sudo configured for this user.\n'
fi
if [[ ! -d /dev/dri ]]; then
    printf 'Preflight: no graphics device detected; graphics drivers or a virtual GPU may be needed.\n'
fi
if command -v systemctl >/dev/null && ! systemctl is-enabled display-manager.service >/dev/null 2>&1; then
    printf 'Preflight: no enabled display manager detected; start Hyprland from a user session or configure a login manager.\n'
fi
printf '%s\n' 'Preflight: network access and a working pacman configuration are required; cloud accounts are configured separately.'
if [[ "$mode" == install && "$assume_yes" != true && -z "$local_model" && -t 0 ]]; then
    printf '%s\n' 'Optional: install a small local text model (Ollama; extra download, disk space and RAM).'
    read -r -p 'Set up local AI without an API key? [y/N] ' local_answer
    if [[ "$local_answer" == [yY] || "$local_answer" == [yY][eE][sS] ]]; then
        local_model=qwen2.5:1.5b
    fi
fi
if [[ "$mode" == install && "$assume_yes" != true && "$enable_services" != true && -t 0 ]]; then
    printf '%s\n' 'Optional: enable NetworkManager and Bluetooth system services (may affect an existing network setup).'
    read -r -p 'Enable these services? [y/N] ' services_answer
    if [[ "$services_answer" == [yY] || "$services_answer" == [yY][eE][sS] ]]; then
        enable_services=true
    fi
fi
if [[ "$mode" == install && "$assume_yes" != true && "$enable_login" != true && -t 0 ]]; then
    printf '%s\n' 'Optional: install and enable SDDM for graphical login (takes effect on the next boot).'
    read -r -p 'Set up graphical login? [y/N] ' login_answer
    if [[ "$login_answer" == [yY] || "$login_answer" == [yY][eE][sS] ]]; then
        enable_login=true
    fi
fi
mapfile -t packages < <(grep -Ev '^[[:space:]]*(#|$)' "$source_dir/arch-packages.txt")
if [[ -n "$local_model" ]]; then packages+=(ollama); fi
if [[ "$enable_login" == true ]]; then packages+=(sddm); fi
printf 'Target: %s\nPackages: %s\n' "$HOME" "${packages[*]}"
printf '%s\n' 'Steps: install official packages; build applications; stage configuration; back up and replace the selected components.'
printf '%s\n' 'Existing Hyprland, Quasar, Chibi Pet and Quasar data directories will be backed up; unrelated files are preserved.'
if [[ "$enable_services" == true ]]; then printf '%s\n' 'NetworkManager and Bluetooth will also be enabled and started.'; fi
if [[ "$enable_login" == true ]]; then printf '%s\n' 'SDDM will be installed and enabled if no display manager is already enabled.'; fi
if [[ -n "$local_model" ]]; then printf 'Ollama will be enabled and model %s downloaded.\n' "$local_model"; fi
if [[ "$mode" == plan ]]; then exit 0; fi
if [[ "$assume_yes" != true ]]; then
    [[ -t 0 ]] || { printf 'Use --yes for non-interactive installation.\n' >&2; exit 1; }
    read -r -p 'Continue? [y/N] ' answer
    [[ "$answer" == [yY] || "$answer" == [yY][eE][sS] ]] || exit 0
fi
if [[ "$skip_packages" != true ]]; then
    command -v sudo >/dev/null || { printf 'sudo is required to install packages.\n' >&2; exit 1; }
    sudo pacman -Syu --needed --noconfirm "${packages[@]}"
else
    if ! pacman -Q "${packages[@]}" >/dev/null 2>&1; then
        printf 'Some packages from arch-packages.txt are missing; run without --skip-packages.\n' >&2
        exit 1
    fi
fi
for cmd in cmake rsync cc python3; do command -v "$cmd" >/dev/null || { printf 'Missing dependency: %s\n' "$cmd" >&2; exit 1; }; done
build_tmp=${TMPDIR:-/tmp}
canonical_home=$(realpath -m -- "$HOME")
canonical_tmp=$(realpath -m -- "$build_tmp")
if [[ "$canonical_tmp" == "$canonical_home" || "$canonical_tmp" == "$canonical_home/"* ]]; then
    # The deployment tool must not stage inside the tree it is modifying.
    build_tmp=/var/tmp
fi
work=$(mktemp -d "$build_tmp/quasar-setup.XXXXXXXX")
trap 'status=$?; if [[ $status -ne 0 ]]; then printf "Installation interrupted. Temporary build files: %s\\n" "$work" >&2; else rm -rf -- "$work"; fi' EXIT
build_dir=${QUASAR_BUILD_CACHE:-$work/build}
for app in quasar control-center session-dialog; do
    cmake -S "$source_dir/apps/$app" -B "$build_dir/$app" -DCMAKE_BUILD_TYPE=Release -DGF_DEV_INSTALL=OFF -DQT_QML_GENERATE_QMLLS_INI=OFF
    case "$app" in
        quasar) targets=(quasar quasar-theme-selector) ;;
        control-center) targets=(quasar-control-center) ;;
        session-dialog) targets=(quasar-session-dialog) ;;
    esac
    cmake --build "$build_dir/$app" --parallel "${QUASAR_BUILD_JOBS:-2}" --target "${targets[@]}"
done
mkdir -p "$work/stage"
DOTS_TARGET_HOME="$work/stage" "$source_dir/installer/install-config.sh" --install
magick "$source_dir/installer/default-wallpaper.svg" "$work/stage/.local/share/quasar/default-wallpaper.png"
meson setup "$work/build-mpvpaper" "$source_dir/third_party/mpvpaper" --buildtype=release
(cd "$work" && meson compile -C "$work/build-mpvpaper" -j "${QUASAR_BUILD_JOBS:-2}")
install -Dm755 "$work/build-mpvpaper/mpvpaper" "$work/stage/.local/bin/mpvpaper"
install -Dm755 "$work/build-mpvpaper/mpvpaper-holder" "$work/stage/.local/bin/mpvpaper-holder"
install -Dm644 "$source_dir/third_party/mpvpaper/LICENSE" "$work/stage/.local/share/licenses/mpvpaper/LICENSE"
install -Dm644 "$source_dir/third_party/mpvpaper/UPSTREAM.txt" "$work/stage/.local/share/licenses/mpvpaper/UPSTREAM.txt"
for font_license in "$source_dir"/apps/control-center/src/app/assets/fonts/licenses/*.txt; do
    install -Dm644 "$font_license" "$work/stage/.local/share/licenses/quasar-control-center-fonts/$(basename "$font_license")"
done
install -Dm644 "$source_dir/apps/control-center/src/app/icons/licenses/lucide-static-1.39.0-LICENSE.txt" "$work/stage/.local/share/licenses/quasar-control-center-icons/lucide-static-1.39.0-LICENSE.txt"
install -Dm644 "$source_dir/apps/control-center/src/app/icons/licenses/tabler-icons-LICENSE.txt" "$work/stage/.local/share/licenses/quasar-control-center-icons/tabler-icons-LICENSE.txt"
install -Dm644 "$source_dir/apps/control-center/src/app/icons/licenses/NOTICE.txt" "$work/stage/.local/share/licenses/quasar-control-center-icons/NOTICE.txt"
cmake --install "$build_dir/quasar" --prefix "$work/stage/.local"
cmake --install "$build_dir/control-center" --prefix "$work/stage/.local"
install -Dm755 "$build_dir/session-dialog/quasar-session-dialog" "$work/stage/.local/bin/quasar-session-dialog"
# D-Bus must not refer to /usr/bin when installed in the user's prefix.
service="$work/stage/.local/share/dbus-1/services/org.quasar.Settings.service"
if [[ -f "$service" ]]; then
    sed -i 's|^Exec=/usr/bin/quasar-control-center$|Exec=/usr/bin/env quasar-control-center|' "$service"
fi
python3 "$source_dir/installer/deploy.py" "$work/stage" "$HOME"
# FolderListModel falls back to HOME when ~/Desktop does not exist.
# Create an empty directory on first install so unrelated files do not appear
# as desktop icons. Preserve any existing directory or symlink.
if [[ ! -e "$HOME/Desktop" && ! -L "$HOME/Desktop" ]]; then
    mkdir -- "$HOME/Desktop"
fi
if [[ "$enable_services" == true ]]; then
    sudo systemctl enable --now NetworkManager.service bluetooth.service
fi
if [[ "$enable_login" == true ]]; then
    if systemctl is-enabled display-manager.service >/dev/null 2>&1; then
        printf '%s\n' 'Existing display manager retained.'
    else
        sudo systemctl enable sddm.service
    fi
fi
if [[ -n "$local_model" ]]; then
    sudo systemctl enable --now ollama.service
    ready=false
    for ((attempt=0; attempt<30; attempt++)); do
        if OLLAMA_HOST=127.0.0.1:11434 ollama list >/dev/null 2>&1; then ready=true; break; fi
        sleep 1
    done
    if [[ "$ready" != true ]]; then
        printf 'Ollama did not become ready; check systemctl status ollama.service.\n' >&2
        exit 1
    fi
    OLLAMA_HOST=127.0.0.1:11434 ollama pull "$local_model"
    python3 "$source_dir/installer/configure_local_model.py" "$local_model"
fi
printf '\nInstalled. Start a Hyprland session, open the AI tab to configure your model and voice, and run ~/.local/bin/quasar-check for status.\n'
printf 'To review backups: ~/.local/bin/quasar-restore --list (packages and system services are not restored).\n'
