#!/bin/bash
# build.sh: package projects.zsh as an importable Alfred workflow.
#   ./build.sh [out.alfredworkflow]     then: open <out> and approve the import
# Host: $GITLAB_HOST, else glab's configured host (glab auth login --hostname <host>).
# Keyword "p": enter opens the project; cmd issues, alt MRs, ctrl pipelines.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
out=${1:-$here/GitLab Projects.alfredworkflow}
host=${GITLAB_HOST:-$(glab config get host 2>/dev/null || true)}
[ -n "$host" ] || { echo "build.sh: no GitLab host: run glab auth login --hostname <host>, or set GITLAB_HOST" >&2; exit 1; }
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
sed "s|@GITLAB_HOST@|$host|" "$here/projects.zsh" > "$work/script.zsh"

sf=2F6C1D8E-5B1A-4C1E-9E0B-6A1F3C2D4E01   # script filter
ou=7A9B3C4D-1E2F-4A5B-8C6D-0E1F2A3B4C02   # open url

jq -n --rawfile script "$work/script.zsh" --arg host "$host" --arg sf "$sf" --arg ou "$ou" '
  def conn($mod; $text): {destinationuid: $ou, modifiers: $mod, modifiersubtext: $text, vitoclose: false};
  {
    bundleid: "org.hobo.gitlab-projects",
    name: "GitLab Projects",
    description: ("p <text>: open a " + $host + " project (cmd issues, alt MRs, ctrl pipelines)"),
    createdby: "hobo",
    webaddress: "",
    readme: ("Source: hobo/mac/alfred/gitlab-projects. Needs glab (logged in to " + $host + ") and jq."),
    disabled: false,
    category: "Productivity",
    connections: {($sf): [
      conn(0; ""),
      conn(1048576; "Issues"),
      conn(524288; "Merge requests"),
      conn(262144; "Pipelines")
    ]},
    objects: [
      {
        uid: $sf, type: "alfred.workflow.input.scriptfilter", version: 3,
        config: {
          keyword: "p", withspace: true, argumenttype: 1,
          argumenttreatemptyqueryasnil: false, argumenttrimmode: 0,
          alfredfiltersresults: true, alfredfiltersresultsmatchmode: 0,
          title: "GitLab projects", subtext: ("Filter my " + $host + " projects"),
          runningsubtext: "Loading projects from GitLab…",
          type: 5, script: $script, scriptfile: "", scriptargtype: 1, escaping: 0,
          queuemode: 1, queuedelaymode: 0, queuedelaycustom: 1, queuedelayimmediatelyinitially: false
        }
      },
      {
        uid: $ou, type: "alfred.workflow.action.openurl", version: 0,
        config: {url: "{query}", browser: "", spaces: "", utf8: true}
      }
    ],
    uidata: {($sf): {xpos: 50, ypos: 50}, ($ou): {xpos: 300, ypos: 50}},
    variablesdontexport: [],
    version: "1.0"
  }' > "$work/info.json"

plutil -convert xml1 -o "$work/info.plist" "$work/info.json"
plutil -lint "$work/info.plist"
rm -f "$out"
(cd "$work" && zip -q -X "$out" info.plist)
echo "built: $out ($host)"
