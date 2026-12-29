#!/bin/bash
# hobo/mac move-in: symlink configs into place, install tools.
#   ./install.sh              links + brew bundle
#   ./install.sh --links      links only
#   ./install.sh --zerotier   also let zerotier-cli run without sudo (asks for sudo once)
#   ./install.sh --alfred     also build the GitLab projects workflow and open it in Alfred
#                             (needs Alfred 5.5+ with Powerpack, and glab auth login first)
# Flags combine: ./install.sh --links --alfred
# Existing files are moved aside to <file>.pre-hobo.<timestamp>.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
ts=$(date +%Y%m%d%H%M%S)
links_only= zerotier= alfred=
for a in "$@"; do
  case $a in
    --links) links_only=1 ;; --zerotier) zerotier=1 ;; --alfred) alfred=1 ;;
    *) echo "unknown option: $a" >&2; exit 2 ;;
  esac
done

link() {  # link <repo-path> <target>
  src="$here/$1"; dst=$2
  mkdir -p "$(dirname "$dst")"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then return; fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    mv "$dst" "$dst.pre-hobo.$ts"; echo "  saved old $dst -> $dst.pre-hobo.$ts"
  fi
  ln -s "$src" "$dst"; echo "  $dst -> $src"
}

echo "== links"
link ghostty/config.ghostty  "$HOME/.config/ghostty/config.ghostty"
link tmux/tmux.conf          "$HOME/.tmux.conf"
link zsh/zshrc               "$HOME/.zshrc"
link finicky/finicky.js      "$HOME/.finicky.js"
link hobo/zt-probe           "$HOME/.config/hobo/zt-probe"
# Hammerspoon: link files, not the dir, so ~/.hammerspoon/.env and Spoons/ stay local
for f in "$here"/hammerspoon/*.lua; do link "hammerspoon/$(basename "$f")" "$HOME/.hammerspoon/$(basename "$f")"; done
for f in "$here"/bin/*; do link "bin/$(basename "$f")" "$HOME/.local/bin/$(basename "$f")"; done
for f in "$here"/home-bin/*; do link "home-bin/$(basename "$f")" "$HOME/bin/$(basename "$f")"; done

echo "== git"
[ -f "$HOME/.gitignore_global" ] || printf '.DS_Store\n' > "$HOME/.gitignore_global"
git config --global core.excludesfile "$HOME/.gitignore_global"

echo "== macOS prefs"
# Rectangle: pressing ⌃⌥←/→ again moves the window to the adjacent display
# instead of cycling 1/2 → 2/3 → 1/3.
defaults write com.knollsoft.Rectangle subsequentExecutionMode -int 1
if pgrep -x Rectangle >/dev/null; then
  osascript -e 'quit app "Rectangle"'
  while pgrep -x Rectangle >/dev/null; do sleep 0.2; done
  open -a Rectangle
fi

if [ -z "$links_only" ]; then
  echo "== brew"
  brew bundle --file="$here/Brewfile"
fi

echo "== claude code hooks"
"$here/claude/merge-hooks.sh" || echo "  claude hooks not installed (see above)" >&2

if [ -n "$zerotier" ]; then
  echo "== zerotier: copying authtoken so zerotier-cli works without sudo"
  d="$HOME/Library/Application Support/ZeroTier/One"
  mkdir -p "$d"
  sudo cat "/Library/Application Support/ZeroTier/One/authtoken.secret" > "$d/authtoken.secret"
  chmod 600 "$d/authtoken.secret"
fi

if [ -n "$alfred" ]; then
  echo "== alfred: GitLab projects workflow"
  wf="$here/alfred/gitlab-projects/GitLab Projects.alfredworkflow"
  if ! glab auth status >/dev/null 2>&1; then
    echo "  skipped: run glab auth login --hostname <your gitlab host>, then ./install.sh --links --alfred" >&2
  elif "$here/alfred/gitlab-projects/build.sh" "$wf"; then
    open "$wf" && echo "  opened in Alfred: approve the import (re-import updates it in place)"
  fi
fi

if tmux info >/dev/null 2>&1; then tmux source-file ~/.tmux.conf && echo "== reloaded running tmux"; fi

cat <<'MSG'

next:
  * open Finicky once and let it become the default browser
    (System Settings > Desktop & Dock > Default web browser)
  * Hammerspoon (DOIO KB16 macropad keys): cp mac/hammerspoon/env.example ~/.hammerspoon/.env,
    fill in ROAM_GRAPH and HA_WEBHOOK, allow Hammerspoon in Privacy & Security > Accessibility,
    then Reload Config from its menu bar icon. Press a Home Assistant key once and click Allow
    when macOS asks to let Hammerspoon find devices on the local network (Privacy & Security >
    Local Network); until then HA requests fail. Flash the pad from mac/doio/ with the DOIO/VIA app.
  * restart Ghostty (or cmd+shift+, to reload)
  * Rectangle: allow it in System Settings > Privacy & Security > Accessibility
  * bt / ch / ze / ff (browser tabs): Firefox and Zen switch tabs by typing into the browser:
    add Ghostty in System Settings > Privacy & Security > Accessibility (and Full Disk
    Access if Firefox's tabs don't show), then restart Ghostty. Chrome asks once to be controlled.
  * GitLab picker for Alfred: glab auth login --hostname <host>, then ./install.sh --links --alfred
    Web Search keywords (Alfred > Features > Web Search), with <host> your GitLab:
      gl   https://<host>/search?scope=projects&search={query}
      gli  https://<host>/search?scope=issues&search={query}
      glm  https://<host>/search?scope=merge_requests&search={query}
MSG
