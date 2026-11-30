#!/usr/bin/env bash
set -euo pipefail

interface=nvktun0
openconnect=/usr/bin/openconnect
process_pattern="^$openconnect --interface=$interface( |$)"
sudo_pattern="^/usr/bin/sudo -n -- $openconnect --interface=$interface( |$)"
profile_script="$(dirname -- "${BASH_SOURCE[0]}")/nvk-vpn-profile.py"

vpn_running() {
    pgrep -f -- "$process_pattern" >/dev/null
}

tunnel_exists() {
    ip link show dev "$interface" >/dev/null 2>&1
}

lock_vpn() {
    local directory=${XDG_RUNTIME_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/hyprland-dotfiles}
    mkdir -p -- "$directory"
    exec 9>"$directory/nvk-vpn.lock"
    flock -n 9 || exit 0
}

connect_vpn() {
    if vpn_running; then
        return 0
    fi

    python3 "$profile_script" connect "$interface"
}

disconnect_vpn() {
    # sudo forwards this signal from its owning user to OpenConnect.
    pkill -TERM -U "$UID" -f -- "$sudo_pattern"
}

watch_vpn() {
    local panel_pid=$PPID last= state
    while kill -0 "$panel_pid" 2>/dev/null; do
        state=disconnected
        if vpn_running; then
            state=connecting
            if tunnel_exists; then state=connected; fi
        fi

        if [[ $state != "$last" ]]; then
            case $state in
                connected)
                    printf '%s\n' '{"text":"VPN","alt":"connected","tooltip":"NVK VPN подключён\nЛКМ — отключить · ПКМ — настройки"}'
                    ;;
                connecting)
                    printf '%s\n' '{"text":"VPN…","alt":"connecting","tooltip":"NVK VPN подключается"}'
                    ;;
                disconnected)
                    printf '%s\n' '{"text":"VPN","alt":"disconnected","tooltip":"NVK VPN отключён\nЛКМ — подключить · ПКМ — настройки"}'
                    ;;
            esac
            last=$state
        fi
        sleep 2
    done
}

case ${1:-status} in
    status)
        if tunnel_exists; then
            printf '%s\n' '{"text": "<span>NVK \uf427 ‏ VPN</span>", "class": "active"}'
        else
            printf '%s\n' '{"text": "<span>NVK 🖧 VPN</span>"}'
        fi
        ;;
    watch)
        watch_vpn
        ;;
    toggle|button)
        lock_vpn
        if vpn_running; then
            if ! disconnect_vpn && vpn_running; then
                notify-send -u critical 'NVK VPN' 'Не удалось остановить текущий сеанс VPN.'
                exit 1
            fi
        else
            connect_vpn
        fi
        ;;
    menu)
        lock_vpn
        exec python3 "$profile_script" menu
        ;;
    *)
        echo 'Usage: nvk-vpn.sh [status|watch|toggle|button|menu]' >&2
        exit 2
        ;;
esac
