#!/usr/bin/env bash
# Moves the charts to a new cheesedb release, the way README.md says:
# a new cheesedb release bumps a chart's minor number (0.3.0 -> 0.4.0).
#
#   .github/scripts/bump-app.sh 0.6.0
#
# Edits, in place:
#   charts/cheesedb-server/Chart.yaml  appVersion, version
#   charts/cheesedb/Chart.yaml         appVersion, version, and the
#                                      version of its cheesedb-server part
#   README.md                          install commands, the image to
#                                      verify, a new row in the version table
# and prints the new version of charts/cheesedb (the published one). Run
# from the repository root.
set -euo pipefail

app=${1:?usage: bump-app.sh <cheesedb version, e.g. 0.6.0>}
semver='^[0-9]+\.[0-9]+\.[0-9]+$'
if ! grep -qE "$semver" <<<"$app"; then
  echo "not a cheesedb version: $app" >&2
  exit 1
fi

server=charts/cheesedb-server/Chart.yaml
top=charts/cheesedb/Chart.yaml
old_app=$(awk -F'"' '/^appVersion:/ {print $2}' "$server")
old_server=$(awk '/^version:/ {print $2}' "$server")
old_top=$(awk '/^version:/ {print $2}' "$top")
for v in "$old_server" "$old_top"; do
  if ! grep -qE "$semver" <<<"$v"; then
    echo "cannot read a chart version: $v" >&2
    exit 1
  fi
done
if [ "$app" = "$old_app" ]; then
  echo "the charts already install cheesedb $app" >&2
  exit 1
fi
# Never move backwards.
if [ "$(printf '%s\n%s\n' "$old_app" "$app" | sort -V | tail -n1)" != "$app" ]; then
  echo "cheesedb $app is older than $old_app, the charts' appVersion" >&2
  exit 1
fi

next_minor() { IFS=. read -r major minor _ <<<"$1"; echo "$major.$((minor + 1)).0"; }
new_server=$(next_minor "$old_server")
new_top=$(next_minor "$old_top")

# perl -pi works the same on Linux and macOS (sed -i does not). Only
# top-level keys match ^version: and ^appVersion: (dependencies are
# indented).
APP=$app NEW=$new_server perl -pi -e '
  s/^appVersion: .*/appVersion: "$ENV{APP}"/;
  s/^version: .*/version: $ENV{NEW}/;
' "$server"
# In charts/cheesedb also the dependency on cheesedb-server: the indented
# version line that follows its name.
APP=$app NEW=$new_top PART=$new_server perl -pi -e '
  s/^appVersion: .*/appVersion: "$ENV{APP}"/;
  s/^version: .*/version: $ENV{NEW}/;
  $in = 1 if /^\s+- name: cheesedb-server\s*$/;
  $in = 0 if /^\s+- name: (?!cheesedb-server\s*$)/;
  if ($in && s/^(\s+)version: .*/$1version: $ENV{PART}/) { $in = 0; }
' "$top"

# README: the install commands, the image in the cosign example, and a new
# first row in the version table ("| 0.4.x | 0.6.0 |").
NEW_ROW="| ${new_top%.0}.x | $app |" APP=$app OLD_APP=$old_app \
NEW_CHART=$new_top OLD_CHART=$old_top perl -pi -e '
  s/--version \Q$ENV{OLD_CHART}\E\b/--version $ENV{NEW_CHART}/g;
  s/cheesedb:\Q$ENV{OLD_APP}\E\b/cheesedb:$ENV{APP}/g;
  if (!$done && $prev =~ /^\| Chart version \|/ && /^\|---\|---\|$/) {
    $_ .= "$ENV{NEW_ROW}\n";
    $done = 1;
  }
  $prev = $_;
' README.md

# Fail if any edit did not land, rather than open a half-done pull request.
grep -qx "appVersion: \"$app\"" "$server"
grep -qx "version: $new_server" "$server"
grep -qx "appVersion: \"$app\"" "$top"
grep -qx "version: $new_top" "$top"
awk '/- name: cheesedb-server/ {f=1} f && /^ +version:/ {print $2; exit}' "$top" | grep -qx "$new_server"
grep -qF -- "--version $new_top" README.md
grep -qF "cheesedb:$app " README.md
grep -qxF "| ${new_top%.0}.x | $app |" README.md

echo "$new_top"
