#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
dry_run=false
same_hardware=false
services=false
user_tools=true
package_args=()
while (($#)); do
    case $1 in
        --dry-run) dry_run=true; package_args+=("$1") ;;
        --same-hardware) same_hardware=true; package_args+=("$1") ;;
        --services) services=true ;;
        --skip-user-tools) user_tools=false ;;
        --local-packages)
            [[ -n ${2:-} ]] || { echo 'Укажи каталог после --local-packages.' >&2; exit 1; }
            package_args+=("$1" "$2")
            shift
            ;;
        -h|--help)
            echo 'Usage: ./install.sh [--dry-run] [--same-hardware] [--services] [--skip-user-tools] [--local-packages DIR]'
            exit 0
            ;;
        *) printf 'Неизвестный аргумент: %s\n' "$1" >&2; exit 1 ;;
    esac
    shift
done

if [[ ! -r /etc/arch-release ]] || ((EUID == 0)); then
    echo 'Запусти install.sh от своего пользователя в установленной Arch Linux.' >&2
    exit 1
fi

status=0
bash "$repo/scripts/install-deps.sh" "${package_args[@]}" || status=$?
if ((status != 0 && status != 10)); then
    exit "$status"
fi

if "$dry_run"; then
    bash "$repo/scripts/copy-configs.sh" --dry-run
    echo 'Установка Oh My Zsh и настройка login shell на zsh.'
    if "$services"; then
        echo 'Включение Docker и libvirt и настройка групп пользователя.'
        if "$same_hardware"; then echo 'Настройка NVIDIA runtime для Docker.'; fi
    fi
    if "$user_tools"; then echo 'Установка расширений VS Code, NVM, Rustup и CLI для Dart, Go, Rust и Node.'; fi
    exit 0
fi

if [[ ! -r $HOME/.oh-my-zsh/oh-my-zsh.sh ]]; then
    git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
fi
bash "$repo/scripts/copy-configs.sh"
username=$(id -un)
login_shell=$(getent passwd "$username" | cut -d: -f7)
if [[ $login_shell != /usr/bin/zsh && $login_shell != /bin/zsh ]]; then
    sudo chsh -s /usr/bin/zsh "$username"
fi
if "$services"; then
    if "$same_hardware"; then sudo nvidia-ctk runtime configure --runtime=docker; fi
    sudo systemctl enable docker.service libvirtd.service
    sudo usermod -aG docker,libvirt,kvm "$username"
fi
if "$user_tools"; then
    bash "$repo/scripts/vscode.sh" || status=10
    bash "$repo/scripts/install-user-tools.sh" || status=10
fi
if ((status)); then
    echo 'Часть установки требует внимания. Проверь сообщения выше и повтори запуск после исправления.' >&2
    exit 1
fi
