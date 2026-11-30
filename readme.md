# Arch Linux и Hyprland

Снимок от 30 ноября 2026 года содержит 1 435 установленных пакетов, из них 129 установлены явно. В него вошли 1 397 пакетов из репозиториев Arch, 28 из AUR и 10 без доступного источника под исходным именем. [Манифест пакетов](packages/installed.tsv)

## Восстановление

Запускай из установленной Arch Linux под своим пользователем с доступом к `sudo`. Для PortProton и 32-битных библиотек включи секцию `[multilib]` вместе с её строкой `Include` в `/etc/pacman.conf`. Для предварительного просмотра нужны `rsync` и загруженные базы всех включённых репозиториев. [Документация pacman.conf](https://man.archlinux.org/man/pacman.conf.5.en)

```sh
./install.sh --dry-run --same-hardware --services
./install.sh --same-hardware --services
```

| Опция | Действие |
| --- | --- |
| `--same-hardware` | Включает ядро `linux`, AMD microcode, `efibootmgr` и NVIDIA-пакеты исходного ПК. Для другого железа опусти флаг и настрой драйвер GPU в базовой системе. |
| `--services` | Включает автозапуск Docker и libvirt, добавляет пользователя в группы `docker`, `libvirt` и `kvm`. Вместе с `--same-hardware` регистрирует NVIDIA runtime в Docker. Службы и членство в группах вступят в силу после перезагрузки. |
| `--skip-user-tools` | Пропускает установку расширений VS Code и пользовательских CLI, NVM и Rustup. Zed и Neovim подхватят расширения и плагины при первом запуске. |
| `--local-packages DIR` | Использует локальные архивы `*.pkg.tar.*` из указанной папки для недоступных извне пакетов и пакетов AUR. Имя и версия должны совпасть со снимком. |

Установщик обновляет систему через `pacman -Syu`, ставит пакеты доступных версий и отмечает явно установленные приложения как явные. Версии исходной машины сохранены для сверки. `yay` собирается во временном каталоге при первом обращении к AUR. Pacman и yay показывают свои запросы подтверждения. [Документация pacman](https://man.archlinux.org/man/pacman.8.en)

При восстановлении ставится официальный `rofi` из Arch. В списке дополнительных пакетов есть `pavucontrol` для Waybar, `brightnessctl` для клавиш яркости, `qemu-desktop` для virt-manager и `dart` для melos. LiveKit, установленный вручную в `/usr/local/bin`, на новой машине берётся из пакета `livekit-bin`. [Поддержка Wayland в Rofi](https://github.com/davatorium/rofi/releases/tag/2.0.0) · [Дополнительные пакеты](packages/additions.tsv)

Восстановление ставит `strata-bin` из AUR. Strata открывает папки и корзину по умолчанию и запускается по `Super+E`. [Ассоциации приложений](configs/mimeapps.list)

Пакет `ashell-bin` из AUR устанавливает панель ashell. Hyprland запускает её при входе. [Настройки панели](configs/ashell/config.toml)

Установщик пропускает пакеты старого Quickshell, прежние утилиты VPN, осиротевшие зависимости и отладочные сборки по списку, который действует и после обновления снимка. [Исключения из восстановления](packages/exclusions.txt)

## Конфиги и обновление снимка

Конфиги из `configs/` идут в `${XDG_CONFIG_HOME:-$HOME/.config}`, файлы из `zsh/` идут в домашний каталог. При перезаписи копия прежних файлов лежит в `${XDG_STATE_HOME:-$HOME/.local/state}/hyprland-dotfiles/backups/` с подкаталогами `config/` и `home/`. Скрипт копирует по содержимому и сохраняет файлы, которых нет в репозитории. Установка выбирает zsh как оболочку входа, а zsh запускает Hyprland при входе на tty1.

Для интерфейса используется Inter, для кода и терминала — JetBrains Mono Nerd Font. Fontconfig задаёт семейства по умолчанию для `sans-serif`, `serif` и `monospace`. Значки входят в пакет JetBrains Mono Nerd Font, а эмодзи берутся из Noto Color Emoji.

```sh
bash scripts/copy-configs.sh --dry-run
bash scripts/copy-configs.sh
./copy-actual-configs.sh --dry-run
./copy-actual-configs.sh
python scripts/snapshot-packages.py
```

`copy-actual-configs.sh` забирает с машины только файлы, для которых в `configs/` или `zsh/` уже есть соответствующий файл. Проверь `git diff` после захвата, особенно если приложения добавили локальные пути или токены. Списки расширений VS Code и CLI находятся в `vscode/extensions.txt` и `packages/`. Dunst использует настройки из пакета.

Для демонстрации экрана Hyprland передаёт Wayland-окружение в D-Bus, который запускает порталы. [Документация Hyprland о порталах](https://wiki.hypr.land/0.57.0/hypr-ecosystem/user/xdg-desktop-portal-hyprland/)

Кнопка VPN в ashell управляет туннелем OpenConnect `nvktun0`. При первом подключении она сохраняет адрес, логин и пароль в KWallet. Правый клик открывает меню правки профиля. Для запуска туннеля из панели нужен доступ к `/usr/bin/openconnect` через `sudo -n`.

## Что взять из личного бэкапа

- Архивы собственных пакетов, которые нужно восстановить через `--local-packages`. Исходные архивы могут лежать в `/var/cache/pacman/pkg/` и `~/.cache/yay/`.
- SSH и GPG, KWallet, VPN, профили Wi‑Fi, браузеров и rclone, настройки OBS, пользовательские desktop-файлы, локальные проекты и привязанные к ним пакеты pnpm. Такие файлы лучше держать в зашифрованном бэкапе отдельно от Git.
- Диски, сети и определения VM libvirt, Docker volumes и специфичные настройки Docker, игровые данные PortProton и PrismLauncher. На исходной машине один `~/PortProton` занимает около 150 ГиБ.
- Для загрузки и сети используй настройки целевой Arch. На исходном ПК сеть поднимают iwd и systemd-networkd, DNS обслуживает systemd-resolved. Подменять готовые `mkinitcpio.conf`, параметры Wi‑Fi или конфиг загрузчика файлами другого хоста рискованно.
