#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
dry_run=false
same_hardware=false
local_packages=
while (($#)); do
    case $1 in
        --dry-run) dry_run=true ;;
        --same-hardware) same_hardware=true ;;
        --local-packages)
            [[ -n ${2:-} && -d $2 ]] || { echo 'Укажи существующий каталог с пакетами.' >&2; exit 1; }
            local_packages=$(realpath -- "$2")
            shift
            ;;
        *) printf 'Неизвестный аргумент: %s\n' "$1" >&2; exit 1 ;;
    esac
    shift
done

if ((EUID == 0)); then
    echo 'Запусти установку от своего пользователя.' >&2
    exit 1
fi

repos=$(pacman-conf --repo-list)
if ! grep -Fxq multilib <<< "$repos"; then
    echo 'Для 32-битных пакетов нужен репозиторий [multilib] в /etc/pacman.conf.' >&2
    exit 1
fi

declare -A archives=()
if [[ -n $local_packages ]]; then
    shopt -s nullglob
    for file in "$local_packages"/*.pkg.tar "$local_packages"/*.pkg.tar.{gz,bz2,xz,zst,lrz,lzo,Z}; do
        metadata=$(pacman -Qp -- "$file")
        archives["$metadata"]=$file
    done
    shopt -u nullglob
fi

if ! "$dry_run"; then
    sudo pacman -Syu --needed -- base-devel git rsync
fi

declare -A available=() installed=() wanted=() archive_by_name=()
repo_packages=()
aur_packages=()
local_names=()
missing_explicit=0
skipped_hardware=()

repo_listing=$(pacman -Slq)
while read -r name; do [[ -z $name ]] || available["$name"]=1; done <<< "$repo_listing"
installed_listing=$(pacman -Qq)
while read -r name; do [[ -z $name ]] || installed["$name"]=1; done <<< "$installed_listing"

queue_package() {
    local name=$1 version=$2 source=$3 reason=$4
    local archive=${archives["$name $version"]:-}

    case $name in
        linux|efibootmgr|amd-ucode|nvidia-open|nvidia-utils|lib32-nvidia-utils|nvidia-container-toolkit|libnvidia-container)
            if ! "$same_hardware"; then
                skipped_hardware+=("$name")
                return
            fi
            ;;
        rofi-lbonn-wayland-git)
            if [[ ! ${installed[$name]:-} && ! ${available[$name]:-} && ! $archive ]]; then
                printf 'Замена: %s → rofi\n' "$name"
                name=rofi
            fi
            ;;
    esac

    if [[ ${installed[$name]:-} || ${wanted[$name]:-} ]]; then
        :
    elif [[ ${available[$name]:-} ]]; then
        repo_packages+=("$name")
    elif [[ $archive ]]; then
        local_names+=("$name")
        archive_by_name["$name"]=$archive
    elif [[ $source == aur ]]; then
        aur_packages+=("$name")
    else
        printf 'Нет источника пакета: %s %s (%s)\n' "$name" "$version" "$reason" >&2
        if [[ $reason == explicit ]]; then
            missing_explicit=1
        fi
        return
    fi
    if [[ $reason == explicit || ! ${wanted[$name]:-} ]]; then
        wanted["$name"]=$reason
    fi
}

while IFS=$'\t' read -r name version source reason; do
    [[ -z $name || $name == \#* ]] || queue_package "$name" "$version" "$source" "$reason"
done < "$repo/packages/installed.tsv"
while IFS=$'\t' read -r name source; do
    [[ -z $name || $name == \#* ]] || queue_package "$name" '' "$source" explicit
done < "$repo/packages/additions.tsv"

printf 'План: %d пакетов из репозиториев, %d из AUR, %d из локальных архивов.\n' \
    "${#repo_packages[@]}" "${#aur_packages[@]}" "${#local_names[@]}"
if ((${#skipped_hardware[@]})); then
    printf 'Профиль исходного ПК (--same-hardware): %s\n' "${skipped_hardware[*]}"
fi
if "$dry_run"; then
    for name in "${repo_packages[@]}"; do printf '  pacman %s\n' "$name"; done
    for name in "${aur_packages[@]}"; do printf '  AUR    %s\n' "$name"; done
    for name in "${local_names[@]}"; do printf '  архив  %s\n' "${archive_by_name[$name]}"; done
    exit 0
fi

if ((${#repo_packages[@]})); then
    sudo pacman -S --needed --asdeps -- "${repo_packages[@]}"
fi

if ((${#aur_packages[@]})) && ! command -v yay >/dev/null; then
    build_dir=$(mktemp -d)
    trap 'rm -rf -- "$build_dir"' EXIT
    git clone --depth=1 https://aur.archlinux.org/yay.git "$build_dir/yay"
    (cd -- "$build_dir/yay" && makepkg --syncdeps --install --needed)
fi
if ((${#aur_packages[@]})); then
    if ! yay -S --aur --needed --asdeps -- "${aur_packages[@]}"; then
        echo 'Часть пакетов AUR не установилась. Итог сверяется с pacman.' >&2
    fi
fi

local_paths=()
for name in "${local_names[@]}"; do
    if ! pacman -Qq -- "$name" >/dev/null 2>&1; then
        local_paths+=("${archive_by_name[$name]}")
    fi
done
if ((${#local_paths[@]})); then
    if ! sudo pacman -U --needed --asdeps -- "${local_paths[@]}"; then
        echo 'Не удалось установить все локальные архивы.' >&2
    fi
fi

installed=()
declare -A explicit=()
installed_listing=$(pacman -Qq)
explicit_listing=$(pacman -Qqe)
while read -r name; do [[ -z $name ]] || installed["$name"]=1; done <<< "$installed_listing"
while read -r name; do [[ -z $name ]] || explicit["$name"]=1; done <<< "$explicit_listing"
mark_explicit=()
incomplete=$missing_explicit
for name in "${!wanted[@]}"; do
    if [[ ! ${installed[$name]:-} ]]; then
        printf 'Не установлен: %s\n' "$name" >&2
        incomplete=1
    elif [[ ${wanted[$name]} == explicit && ! ${explicit[$name]:-} ]]; then
        mark_explicit+=("$name")
    fi
done
if ((${#mark_explicit[@]})); then
    sudo pacman -D --asexplicit -- "${mark_explicit[@]}"
fi
if ((incomplete)); then
    exit 10
fi
