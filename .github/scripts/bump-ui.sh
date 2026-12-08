#!/usr/bin/env bash
# Moves the charts to a new cheesedb-ui release, the same way bump-app.sh
# does for cheesedb: a new UI release bumps the UI chart's minor number,
# and the published chart (charts/cheesedb) gets its next minor version
# once, even when cheesedb moves in the same pull request.
#
#   .github/scripts/bump-ui.sh 0.3.0 no    # only the UI is new
#   .github/scripts/bump-ui.sh 0.3.0 yes   # bump-app.sh already ran
#
# Edits, in place:
#   charts/cheesedb-ui/Chart.yaml  appVersion, version
#   charts/cheesedb/Chart.yaml     the version of its cheesedb-ui part, and
#                                  its own version unless bump-app.sh
#                                  already moved it
#   README.md                      install commands and the version table
# and prints the new version of charts/cheesedb. Run from the repository
# root.
set -euo pipefail

ui=${1:?usage: bump-ui.sh <cheesedb-ui version, e.g. 0.3.0> <yes|no: bump-app.sh already ran>}
app_ran=${2:?usage: bump-ui.sh <cheesedb-ui version> <yes|no>}
semver='^[0-9]+\.[0-9]+\.[0-9]+$'
if ! grep -qE "$semver" <<<"$ui"; then
  echo "not a cheesedb-ui version: $ui" >&2
  exit 1
fi
case "$app_ran" in yes|no) ;; *) echo "second argument must be yes or no" >&2; exit 1 ;; esac

part=charts/cheesedb-ui/Chart.yaml
top=charts/cheesedb/Chart.yaml
old_ui=$(awk -F'"' '/^appVersion:/ {print $2}' "$part")
old_part=$(awk '/^version:/ {print $2}' "$part")
old_top=$(awk '/^version:/ {print $2}' "$top")
app=$(awk -F'"' '/^appVersion:/ {print $2}' "$top")
for v in "$old_part" "$old_top"; do
  if ! grep -qE "$semver" <<<"$v"; then
    echo "cannot read a chart version: $v" >&2
    exit 1
  fi
done
if [ "$ui" = "$old_ui" ]; then
  echo "the charts already install the UI $ui" >&2
  exit 1
fi
# Never move backwards.
if [ "$(printf '%s\n%s\n' "$old_ui" "$ui" | sort -V | tail -n1)" != "$ui" ]; then
  echo "cheesedb-ui $ui is older than $old_ui, the UI chart's appVersion" >&2
  exit 1
fi

next_minor() { IFS=. read -r major minor _ <<<"$1"; echo "$major.$((minor + 1)).0"; }
new_part=$(next_minor "$old_part")
if [ "$app_ran" = yes ]; then
  new_top=$old_top
else
  new_top=$(next_minor "$old_top")
fi

UI=$ui NEW=$new_part perl -pi -e '
  s/^appVersion: .*/appVersion: "$ENV{UI}"/;
  s/^version: .*/version: $ENV{NEW}/;
' "$part"
# In charts/cheesedb the dependency on cheesedb-ui (the indented version
# line that follows its name) and, unless bump-app.sh did, the top version.
NEW=$new_top PART=$new_part perl -pi -e '
  s/^version: .*/version: $ENV{NEW}/;
  $in = 1 if /^\s+- name: cheesedb-ui\s*$/;
  $in = 0 if /^\s+- name: (?!cheesedb-ui\s*$)/;
  if ($in && s/^(\s+)version: .*/$1version: $ENV{PART}/) { $in = 0; }
' "$top"

# README: when only the UI moved, the install commands and a new first row
# in the version table; when bump-app.sh added that row already, the UI is
# appended to it.
if [ "$app_ran" = yes ]; then
  ROW="| ${new_top%.0}.x | $app |" NEW_ROW="| ${new_top%.0}.x | $app, and the UI $ui |" perl -pi -e '
    s/^\Q$ENV{ROW}\E$/$ENV{NEW_ROW}/;
  ' README.md
else
  NEW_ROW="| ${new_top%.0}.x | $app, and the UI $ui |" NEW_CHART=$new_top OLD_CHART=$old_top perl -pi -e '
    s/--version \Q$ENV{OLD_CHART}\E\b/--version $ENV{NEW_CHART}/g;
    if (!$done && $prev =~ /^\| Chart version \|/ && /^\|---\|---\|$/) {
      $_ .= "$ENV{NEW_ROW}\n";
      $done = 1;
    }
    $prev = $_;
  ' README.md
fi

# Fail if any edit did not land, rather than open a half-done pull request.
grep -qx "appVersion: \"$ui\"" "$part"
grep -qx "version: $new_part" "$part"
grep -qx "version: $new_top" "$top"
awk '/- name: cheesedb-ui/ {f=1} f && /^ +version:/ {print $2; exit}' "$top" | grep -qx "$new_part"
grep -qF -- "--version $new_top" README.md
grep -qxF "| ${new_top%.0}.x | $app, and the UI $ui |" README.md

echo "$new_top"
