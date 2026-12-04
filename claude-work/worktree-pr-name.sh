#!/usr/bin/env bash
set -euo pipefail

input="$(cat)"
event="$(jq -r '.hook_event_name // empty' <<<"$input")"
cwd="$(jq -r '.cwd // empty' <<<"$input")"

if [ "$event" = "PostToolUse" ]; then
  cmd="$(jq -r '.tool_input.command // empty' <<<"$input")"
  [[ "$cmd" =~ gh[[:space:]]+pr[[:space:]]+(create|edit) ]] || exit 0
fi

cd "${cwd:-.}"
root="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
main="$(cd "$(git rev-parse --path-format=absolute --git-common-dir)/.." && pwd)"
[ "$root" != "$main" ] || exit 0

pr="$(gh pr view --json number,title,author --jq '"\(.number)\t\(.author.login)\t\(.title)"' 2>/dev/null)" || exit 0
IFS=$'\t' read -r number author title <<<"$pr"
name="$number: $title"
me="$(gh api user --jq .login 2>/dev/null)" || exit 0
[ "$author" = "$me" ] || name="RV: $name"

worktree="$(orca worktree show --worktree "path:$root" --json 2>/dev/null)" || exit 0
current="$(jq -r '.result.worktree.displayName // empty' <<<"$worktree")"
[ "$current" != "$name" ] || exit 0

orca worktree set --worktree "path:$root" --display-name "$name" --pr "$number" --json >/dev/null
