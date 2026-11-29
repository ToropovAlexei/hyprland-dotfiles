#!/usr/bin/env bash

config_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P) || exit 1
exec rofi -show drun -theme "$config_dir/launcher.rasi"
