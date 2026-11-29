[[ ! -r "${CARGO_HOME:-$HOME/.cargo}/env" ]] || source "${CARGO_HOME:-$HOME/.cargo}/env"
typeset -U path
path=("$HOME/.local/bin" "$HOME/go/bin" "${PUB_CACHE:-$HOME/.pub-cache}/bin" $path)
