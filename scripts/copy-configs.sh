#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
config_home=${XDG_CONFIG_HOME:-$HOME/.config}
state_home=${XDG_STATE_HOME:-$HOME/.local/state}
dry_run=false
capture=false
for arg in "$@"; do
    case $arg in
        --dry-run) dry_run=true ;;
        --capture) capture=true ;;
        *) printf 'Неизвестный аргумент: %s\n' "$arg" >&2; exit 1 ;;
    esac
done

if ((EUID == 0)); then
    echo 'Запусти копирование от своего пользователя.' >&2
    exit 1
fi

backup_dir=
trap 'if [[ -n $backup_dir ]] && ! rmdir -- "$backup_dir" 2>/dev/null; then
    printf "Резервная копия изменённых файлов: %s\n" "$backup_dir"
fi' EXIT
options=(-r --checksum --mkpath --itemize-changes)

sync_tree() {
    local source=$1 destination=$2
    shift 2
    if "$capture"; then
        printf '%s\0' "${files[@]}" |
            rsync "${options[@]}" "$@" --from0 --files-from=- -- "$source/" "$destination/"
    else
        rsync "${options[@]}" "$@" -- "$source/" "$destination/"
    fi
}

copy_tree() {
    local managed=$1 live=$2 group=$3
    local source=$managed destination=$live
    local file changes
    local -a files=()

    if "$capture"; then
        [[ -d $live ]] || return 0
        source=$(cd -- "$live" && pwd -P)
        destination=$managed
        while IFS= read -r -d '' file; do
            if [[ -f $source/$file && $(realpath -- "$source/$file") == "$source/$file" ]]; then
                files+=("$file")
            fi
        done < <(cd -- "$managed" && find . -type f -printf '%P\0')
        ((${#files[@]})) || return 0
    fi

    changes=$(sync_tree "$source" "$destination" --dry-run)
    [[ -n $changes ]] || return 0
    printf '%s\n' "$destination"
    if "$dry_run"; then
        printf '%s\n' "$changes"
        return
    fi

    if [[ -z $backup_dir ]]; then
        local backup_root=$state_home/hyprland-dotfiles/backups
        mkdir -p -- "$backup_root"
        backup_dir=$(mktemp -d -- "$backup_root/$(date +%Y%m%d-%H%M%S).XXXXXX")
    fi
    sync_tree "$source" "$destination" --delay-updates --backup --backup-dir="$backup_dir/$group"
}

copy_tree "$repo/configs" "$config_home" config
copy_tree "$repo/zsh" "$HOME" home
