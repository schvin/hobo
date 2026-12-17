#!/bin/zsh --no-rcs
# Alfred Script Filter: my GitLab projects (read-only API).
# Inlined into the workflow by build.sh, which fills in the host. Test it alone with:
#   env -i HOME="$HOME" USER="$USER" GITLAB_HOST=<host> /bin/zsh projects.zsh
# Success is cached by Alfred for an hour (stale results shown while it
# refreshes); a failure shows one error item and is never cached.
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
export GITLAB_HOST=${GITLAB_HOST:-@GITLAB_HOST@}   # build.sh substitutes the placeholder

err() {  # err <title> <subtitle>: one unclickable item, no cache key (no jq needed)
  local t=${1//\\/\\\\} s=${2//\\/\\\\}
  t=${t//\"/\\\"} s=${s//\"/\\\"}
  printf '{"items":[{"title":"%s","subtitle":"%s","valid":false}]}\n' "$t" "$s"
  exit 0
}

[[ $GITLAB_HOST == @*@ ]] && err "GitLab projects: no host set" "Rebuild with GITLAB_HOST=<host> ./build.sh"
(( $+commands[glab] && $+commands[jq] )) || err "GitLab projects: glab or jq missing" "brew install glab jq"

tmp=$(mktemp -t alfred-gitlab) || err "GitLab projects: mktemp failed" ""
trap 'rm -f "$tmp" "$tmp.err"' EXIT

if ! glab api --paginate "projects?membership=true&simple=true&archived=false&per_page=100" >"$tmp" 2>"$tmp.err"; then
  # glab wraps its message over several lines: join them, drop the ERROR
  # banner and the 'Get "<url>": ' prefix.
  msg=$(tr -s '[:space:]' ' ' <"$tmp.err" | sed -E -e 's/^ *(ERROR )?//' -e 's/^glab: //' -e 's/^[A-Za-z]+ "[^"]*": //' -e 's/ *$//')
  case $msg in
    *401*|*403*|*auth*|*token*) err "GitLab: not authorised (${msg:-no detail})" "Run: glab auth login --hostname $GITLAB_HOST" ;;
    *) err "GitLab: request failed" "${msg:-glab api exited with an error}" ;;
  esac
fi

# glab --paginate prints one JSON array per page; -s + add merges them.
jq -s '{
  cache: {seconds: 3600, loosereload: true},
  items: (add // [] | map({
    uid: (.id | tostring),
    title: .name,
    subtitle: .path_with_namespace,
    arg: .web_url,
    quicklookurl: .web_url,
    # as typed ("os-images", "netops/os-images") and split into words ("os images")
    match: ((.name + " " + .path_with_namespace) | . + " " + gsub("[/_.-]"; " ")),
    mods: {
      cmd:  {arg: (.web_url + "/-/issues"),         subtitle: "Issues"},
      alt:  {arg: (.web_url + "/-/merge_requests"), subtitle: "Merge requests"},
      ctrl: {arg: (.web_url + "/-/pipelines"),      subtitle: "Pipelines"}
    }
  }))
}' "$tmp" 2>/dev/null || err "GitLab: couldn't parse the API response" "Try again; check glab api projects by hand"
