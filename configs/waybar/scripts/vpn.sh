#!/usr/bin/env bash
exec bash "$(dirname -- "${BASH_SOURCE[0]}")/../../hypr/scripts/nvk-vpn.sh" "$@"
