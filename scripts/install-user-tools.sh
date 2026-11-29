#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
if ((EUID == 0)); then
    echo 'Запусти установку CLI от своего пользователя.' >&2
    exit 1
fi

install_npm_packages() {
    local prefix=$1 wanted name version
    shift
    local -a missing=()
    for wanted in "$@"; do
        name=${wanted%@*}
        version=${wanted##*@}
        if ! jq -e --arg version "$version" '.version == $version' \
            "$prefix/lib/node_modules/$name/package.json" >/dev/null 2>&1; then
            missing+=("$wanted")
        fi
    done
    if ((${#missing[@]})); then
        npm install --global --prefix "$prefix" --no-audit --no-fund -- "${missing[@]}"
    fi
}

mapfile -t global_npm < <(awk 'NF && !/^#/' "$repo/packages/npm-global.txt")
PATH=/usr/bin:$PATH install_npm_packages "$HOME/.local" "${global_npm[@]}"

(
    export NVM_DIR=${NVM_DIR:-$HOME/.nvm}
    if [[ ! -r $NVM_DIR/nvm.sh ]]; then
        git clone --depth=1 --branch v0.40.3 https://github.com/nvm-sh/nvm.git "$NVM_DIR"
    fi
    set +u
    source "$NVM_DIR/nvm.sh" --no-use
    while IFS=$'\t' read -r version globals; do
        [[ -n $version && $version != \#* ]] || continue
        prefix=$NVM_DIR/versions/node/$version
        if [[ ! -x $prefix/bin/node ]]; then
            nvm install "$version"
        fi
        nvm use --silent "$version"
        read -r -a packages <<< "$globals"
        install_npm_packages "$prefix" "${packages[@]}"
    done < "$repo/packages/nvm.tsv"
    nvm alias default 23
)

go_bin=$HOME/go/bin
while IFS=$'\t' read -r binary package version tags; do
    [[ -n $binary && $binary != \#* ]] || continue
    if [[ ! -x $go_bin/$binary ]]; then
        flags=()
        if [[ $tags ]]; then flags=(-tags "$tags"); fi
        GOBIN=$go_bin go install "${flags[@]}" "$package@$version"
    fi
done < "$repo/packages/go.tsv"

if [[ ! -x ${PUB_CACHE:-$HOME/.pub-cache}/bin/melos ]]; then
    dart pub global activate melos 7.5.1
fi

cargo_bin=${CARGO_HOME:-$HOME/.cargo}/bin
rustup=$cargo_bin/rustup
if [[ ! -x $rustup ]]; then
    installer=$(mktemp)
    trap 'rm -f -- "$installer"' EXIT
    curl --proto '=https' --tlsv1.2 -fsSL https://sh.rustup.rs -o "$installer"
    RUSTUP_INIT_SKIP_PATH_CHECK=yes sh "$installer" -y --no-modify-path --profile minimal --default-toolchain none
fi

toolchains=$("$rustup" toolchain list)
while read -r toolchain; do
    [[ -n $toolchain && $toolchain != \#* ]] || continue
    if ! grep -Fq -- "$toolchain-" <<< "$toolchains"; then
        "$rustup" toolchain install "$toolchain" --profile minimal
    fi
done < "$repo/packages/rustup.txt"
"$rustup" default stable
"$rustup" component add --toolchain stable clippy llvm-tools rust-analyzer rust-docs rust-src rustfmt
"$rustup" target add --toolchain stable wasm32-unknown-unknown

cargo=$cargo_bin/cargo
crates=$("$cargo" +stable install --list)
while IFS=$'\t' read -r crate version remote; do
    [[ -n $crate && $crate != \#* ]] || continue
    if ! grep -Fq -- "$crate v" <<< "$crates"; then
        if [[ $remote ]]; then
            "$cargo" +stable install --locked --git "$remote" --rev "$version" "$crate"
        else
            "$cargo" +stable install --locked --version "=$version" "$crate"
        fi
    fi
done < "$repo/packages/cargo.tsv"
