#!/usr/bin/env bash
set -euo pipefail

dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP
systemctl --user restart xdg-desktop-portal-hyprland.service xdg-desktop-portal.service
