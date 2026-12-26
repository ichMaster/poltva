#!/bin/sh
# Rebuilds the models in models/ from their Blender scripts.
#   tools/build_models.sh                 all of them
#   tools/build_models.sh zone_4 lamp     only tools/blender/zone_4.py and lamp.py
set -e
cd "$(dirname "$0")/.."
LOG=$(mktemp)
trap 'rm -f "$LOG"' EXIT
# Not in a pipe: the exit code would be the one of the last command.
blender --background --python-exit-code 1 --python tools/blender/build_all.py -- "$@" >"$LOG" 2>&1 || {
	cat "$LOG" >&2
	echo "build_models.sh: a model script failed; the models may be a mix of old and new" >&2
	exit 1
}
grep '^\[poltva\]' "$LOG"
