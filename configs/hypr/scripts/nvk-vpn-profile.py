#!/usr/bin/env python3

import argparse
import json
import os
import subprocess
import time
from pathlib import Path
from urllib.parse import urlsplit


TITLE = "NVK VPN"
ATTRIBUTES = ("application", "hyprland-dotfiles", "profile", "nvk-vpn")
FIELDS = ("server", "login", "password")
SEPARATOR = "\x1f"


class Cancelled(Exception):
    pass


class ProfileError(Exception):
    pass


def dialog(command, content=None):
    result = subprocess.run(command, input=content, capture_output=True, text=True)
    if result.returncode == 1:
        raise Cancelled
    if result.returncode:
        raise ProfileError("Не удалось открыть окно настройки VPN.")
    return result.stdout.removesuffix("\n")


def normalize(field, value):
    if not isinstance(value, str) or any(char in value for char in "\r\n\0"):
        raise ProfileError("Поля VPN должны быть однострочными.")
    value = value if field == "password" else value.strip()
    if not value:
        raise ProfileError("Заполни адрес, логин и пароль VPN.")
    if field != "server":
        return value

    url = value if "://" in value else f"https://{value}"
    try:
        parts = urlsplit(url)
        if (
            parts.scheme != "https" or not parts.hostname or parts.username is not None
            or parts.port == 0 or parts.fragment or "\\" in url
            or any(char.isspace() or ord(char) < 32 or ord(char) == 127 for char in url)
        ):
            raise ValueError
    except ValueError:
        raise ProfileError("Введи имя сервера или адрес HTTPS без логина и пароля.") from None
    return url


def load_profile():
    result = subprocess.run(
        ["secret-tool", "lookup", *ATTRIBUTES], capture_output=True, text=True,
    )
    if result.returncode == 1 and not (result.stdout or result.stderr.strip()):
        return None
    if result.returncode:
        raise ProfileError("Не удалось прочитать профиль. Проверь, что KWallet разблокирован.")
    try:
        profile = json.loads(result.stdout)
        return {field: normalize(field, profile[field]) for field in FIELDS}
    except (ValueError, KeyError, TypeError, ProfileError):
        raise ProfileError("Профиль повреждён. Настрой его целиком через меню VPN.") from None


def save_profile(profile):
    result = subprocess.run(
        ["secret-tool", "store", f"--label={TITLE}", *ATTRIBUTES],
        input=json.dumps(profile, ensure_ascii=False),
        capture_output=True,
        text=True,
    )
    if result.returncode:
        raise ProfileError("Не удалось сохранить профиль в KWallet.")


def ask_profile():
    values = dialog([
        "zenity", "--forms", f"--title={TITLE}", "--width=440",
        "--text=Профиль будет сохранён в KWallet.",
        "--add-entry=Адрес сервера", "--add-entry=Логин", "--add-password=Пароль",
        f"--separator={SEPARATOR}", "--ok-label=Сохранить",
    ]).split(SEPARATOR, maxsplit=2)
    if len(values) != len(FIELDS):
        raise ProfileError("Не удалось прочитать поля формы VPN.")
    return {field: normalize(field, value) for field, value in zip(FIELDS, values)}


def edit_profile():
    options = ("Изменить адрес", "Изменить логин", "Изменить пароль", "Настроить профиль целиком")
    config_home = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    theme = config_home / "rofi" / "launcher.rasi"
    command = ["rofi", "-dmenu", "-sync", "-no-custom", "-format", "i", "-p", TITLE]
    if theme.is_file():
        command.extend([
            "-theme", str(theme),
            "-theme-str",
            'window { width: 360px; } mainbox { children: [ "listview" ]; padding: 8px; } '
            'listview { lines: 4; }',
        ])

    choice = dialog(command, "\n".join(options) + "\n")
    if choice not in ("0", "1", "2", "3"):
        raise Cancelled
    if choice == "3":
        profile = ask_profile()
    else:
        profile = load_profile()
        if profile is None:
            profile = ask_profile()
        else:
            index = int(choice)
            field = FIELDS[index]
            prompt = ("Новый адрес сервера", "Новый логин", "Новый пароль")[index]
            entry = ["zenity", "--entry", f"--title={TITLE}", f"--text={prompt}", "--ok-label=Сохранить"]
            if field == "password":
                entry.append("--hide-text")
            profile[field] = normalize(field, dialog(entry))

    save_profile(profile)
    subprocess.run(["notify-send", TITLE, "Профиль сохранён в KWallet."], check=False)


def connect(interface):
    profile = load_profile()
    if profile is None:
        profile = ask_profile()
        save_profile(profile)

    command = [
        "/usr/bin/sudo", "-n", "--", "/usr/bin/openconnect", f"--interface={interface}",
        "--protocol=anyconnect", f"--user={profile['login']}", "--authgroup=internal",
        "--http-auth=Basic", "--non-inter", "--passwd-on-stdin", "--", profile["server"],
    ]
    # Keep sudo supervising OpenConnect so its owning user can stop the tunnel.
    process = subprocess.Popen(
        command,
        stdin=subprocess.PIPE,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
        text=True,
    )
    try:
        with process.stdin:
            process.stdin.write(profile["password"] + "\n")
    except BrokenPipeError:
        pass

    tunnel = Path("/sys/class/net") / interface
    while process.poll() is None:
        if tunnel.exists():
            return 0
        time.sleep(0.15)
    if process.returncode:
        raise ProfileError("Не удалось подключить VPN. Проверь профиль и доступность сервера.")
    return 0


def main():
    parser = argparse.ArgumentParser()
    actions = parser.add_subparsers(dest="action", required=True)
    connection = actions.add_parser("connect")
    connection.add_argument("interface")
    actions.add_parser("menu")
    args = parser.parse_args()

    try:
        if args.action == "menu":
            edit_profile()
            return 0
        return connect(args.interface)
    except Cancelled:
        return 0
    except (ProfileError, OSError) as error:
        message = str(error) if isinstance(error, ProfileError) else "Не удалось запустить утилиты VPN."
        subprocess.run(["notify-send", "-u", "critical", TITLE, message], check=False)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
