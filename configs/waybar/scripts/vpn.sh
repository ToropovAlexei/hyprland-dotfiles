#!/usr/bin/env bash
set -euo pipefail

interface=nvktun0
openconnect=/usr/bin/openconnect
# Match the instance launched by Waybar, including during authentication.
process_pattern="^$openconnect --interface=$interface( |$)"

case ${1:-status} in
    status)
        if ip link show dev "$interface" >/dev/null 2>&1; then
            printf '%s\n' '{"text": "<span>NVK \uf427 ‏ VPN</span>", "class": "active"}'
        else
            printf '%s\n' '{"text": "<span>NVK 🖧 VPN</span>"}'
        fi
        exit 0
        ;;
    toggle) ;;
    *) echo 'Usage: vpn.sh [status|toggle]' >&2; exit 2 ;;
esac

if pgrep -f -- "$process_pattern" >/dev/null; then
    exec sudo pkill -TERM -f -- "$process_pattern"
fi

credentials_file=$HOME/work/credentials
if [[ ! -r $credentials_file ]]; then
    printf 'Файл настроек VPN недоступен: %s\n' "$credentials_file" >&2
    exit 1
fi

login=
password=
server=
while IFS= read -r line || [[ -n $line ]]; do
    case $line in
        'login '*) login=${line#login } ;;
        'password '*) password=${line#password } ;;
        'server '*) server=${line#server } ;;
    esac
done < "$credentials_file"
if [[ -z $login || -z $password || -z $server ]]; then
    echo 'Укажи login, password и server в настройках VPN.' >&2
    exit 1
fi

sudo -v
printf '%s\n' "$password" |
    sudo -n "$openconnect" "--interface=$interface" --protocol=anyconnect \
        --user="$login" --authgroup=internal --http-auth=Basic --passwd-on-stdin -- "$server"
