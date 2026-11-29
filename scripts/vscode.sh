#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
if ! command -v code >/dev/null; then
    echo 'Команда code недоступна. Расширения VS Code ещё нужно установить.' >&2
    exit 1
fi

installed=$(code --list-extensions)
status=0
while read -r extension; do
    [[ -n $extension && $extension != \#* ]] || continue
    if ! grep -Fxiq -- "$extension" <<< "$installed"; then
        code --install-extension "$extension" || status=1
    fi
done < "$repo/vscode/extensions.txt"
exit "$status"
