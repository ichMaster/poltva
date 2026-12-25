#!/bin/sh
# Makes the sounds in audio/effects/ again from the scripts in tools/sounds/ and imports them.
#   tools/make_sounds.sh              all of them, about half a minute
#   tools/make_sounds.sh bell stove   only these
set -e
cd "$(dirname "$0")/.."
. tools/common.sh
LOG=$(mktemp)
trap 'rm -f "$LOG"' EXIT
# Not in a pipe: the exit code would be the one of the last command.
blender --background --python-exit-code 1 --python tools/sounds/build_all.py -- "$@" >"$LOG" 2>&1 || {
	cat "$LOG" >&2
	echo "make_sounds.sh: a sound failed; the files may be a mix of old and new" >&2
	exit 1
}
grep '^\[poltva\]' "$LOG"
import_project
