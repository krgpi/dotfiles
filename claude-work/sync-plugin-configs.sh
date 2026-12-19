#!/bin/bash
set -euo pipefail

dotfiles="$HOME/Developer/dotfiles"
personal="$dotfiles/claude/settings.json"
work="$dotfiles/claude-work/settings.json"

changed="$(jq -r '.file_path // empty')"
[ -n "$changed" ] || exit 0
changed="$(realpath "$changed")"

case "$changed" in
  "$personal") src="$personal"; dst="$work" ;;
  "$work") src="$work"; dst="$personal" ;;
  *) exit 0 ;;
esac

out="$(jq --slurpfile src "$src" '
  if $src[0] | has("pluginConfigs") then .pluginConfigs = $src[0].pluginConfigs else del(.pluginConfigs) end
' "$dst")"

if [ "$out" != "$(cat "$dst")" ]; then
  printf '%s\n' "$out" > "$dst"
fi
