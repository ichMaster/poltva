#!/bin/sh
# Rebuilds the sets of the teaser: teaser/models/*.glb and teaser/sets/*.tscn.
#   tools/blender/teaser/build.sh            all of them
#   tools/blender/teaser/build.sh 02 shared  only set_02_*.py and shared.py
# Then godot --headless --path . --import takes the new models in.
set -e
cd "$(dirname "$0")/../../.."
LOG=$(mktemp)
trap 'rm -f "$LOG"' EXIT
blender --background --python-exit-code 1 --python tools/blender/teaser/build_all.py -- "$@" >"$LOG" 2>&1 || {
	cat "$LOG" >&2
	echo "build.sh: a script failed; the models may be a mix of old and new" >&2
	exit 1
}
grep '^\[teaser\]' "$LOG"
