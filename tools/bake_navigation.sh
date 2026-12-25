#!/bin/sh
# Bakes the navigation of the level into level/navigation/, one file per water state with the
# meshes to walk on, to swim on and for feelers.
# Run it after every change of the level: of colliders, rungs, links or markers.
#   tools/bake_navigation.sh            bake
#   tools/bake_navigation.sh --check    only tell whether the baked files are up to date
# Exit code 0 means that it succeeded, or that the files are up to date.
set -e
cd "$(dirname "$0")/.."
. tools/common.sh
import_project
LOG=$(mktemp)
trap 'rm -f "$LOG"' EXIT
STATUS=0
# One physics frame per frame. A bake needs about 20 of them; the limit ends a run whose
# script could not be loaded.
godot --headless --fixed-fps 60 --quit-after 600 --path . res://tools/navigation/bake.tscn \
	-- "$@" >"$LOG" 2>&1 || STATUS=$?
if grep -q 'ERROR' "$LOG" || ! grep -q '^\[navigation\]' "$LOG"; then
	cat "$LOG" >&2
	echo "bake_navigation.sh: failed" >&2
	exit 1
fi
grep '^\[navigation\]' "$LOG"
exit $STATUS
