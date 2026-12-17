#!/bin/bash
# Merge hooks.json into ~/.claude/settings.json (run by ../install.sh; safe to rerun).
# Merged rather than symlinked because Claude Code writes its own, per-machine
# settings to that file. Only tmux-claude-state hooks are replaced; every other
# setting and hook is kept. The old file is saved as settings.json.pre-hobo.<timestamp>.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
settings="$HOME/.claude/settings.json"
command -v jq >/dev/null || { echo "  jq not found, skipped claude hooks" >&2; exit 1; }

mkdir -p "$HOME/.claude"
old='{}'
[ -s "$settings" ] && old=$(cat "$settings")
new=$(jq --slurpfile ours "$here/hooks.json" '
  def mine: (.command // "") | contains("tmux-claude-state");
  .hooks = (
    (.hooks // {})
    # drop our old entries, and any group or event that leaves empty
    | map_values(map(.hooks |= map(select(mine | not))) | map(select(.hooks | length > 0)))
    | with_entries(select(.value | length > 0))
    | reduce ($ours[0] | to_entries[]) as $e (.; .[$e.key] += $e.value)
  )' <<<"$old")

[ "$(jq -S . <<<"$old")" = "$(jq -S . <<<"$new")" ] && exit 0
if [ -e "$settings" ]; then
  bak="$settings.pre-hobo.$(date +%Y%m%d%H%M%S)"
  cp -p "$settings" "$bak"; echo "  saved old $settings -> $bak"
fi
printf '%s\n' "$new" > "$settings"
echo "  merged tmux-claude-state hooks into $settings"
