#!/bin/bash
set -euo pipefail

CONFIG="$HOME/.codex/config.toml"

mkdir -p "$(dirname "$CONFIG")"
touch "$CONFIG"

set_top_level() {
    local key="$1"
    local line="$key = $2"

    if awk -v line="$line" '/^\[/ { exit 1 } $0 == line { found = 1; exit } END { exit !found }' "$CONFIG"; then
        echo "$key is already set"
        return
    fi

    local tmp
    tmp="$(mktemp "$CONFIG.XXXXXX")"
    awk -v key="$key" -v line="$line" '
        !done && /^\[/ { if (!found) print line; done = 1 }
        !done && $0 ~ "^" key "[ \t]*=" { print line; found = 1; next }
        { print }
        END { if (!done && !found) print line }
    ' "$CONFIG" > "$tmp"
    # cat で上書きするのは、config.toml のパーミッション (600) を保つため
    cat "$tmp" > "$CONFIG"
    rm "$tmp"
    echo "Set $line"
}

set_top_level approval_policy '"never"'
set_top_level sandbox_mode '"danger-full-access"'
