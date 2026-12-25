#!/bin/sh
# Makes the draft recordings in audio/voice/ from data/lines.json with the scripts in
# tools/voices/ and imports them.
#   tools/make_voices.sh                      every line that has changed
#   tools/make_voices.sh teofila_bell_01      only these
#   tools/make_voices.sh --check [id ...]     measures the voices and the recordings
set -e
cd "$(dirname "$0")/.."
. tools/common.sh
SCRIPT=tools/voices/build_all.py
if [ "$1" = "--check" ]; then
	SCRIPT=tools/voices/check.py
	shift
fi
LOG=$(mktemp)
trap 'rm -f "$LOG"' EXIT
# Not in a pipe: the exit code would be the one of the last command.
blender --background --factory-startup --python-exit-code 1 --python "$SCRIPT" -- "$@" >"$LOG" 2>&1 || {
	cat "$LOG" >&2
	echo "make_voices.sh: failed" >&2
	exit 1
}
grep '^\[poltva\]' "$LOG"
[ "$SCRIPT" = tools/voices/check.py ] || import_project
