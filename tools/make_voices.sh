#!/bin/sh
# Makes the recordings in audio/voice/ from data/lines.json with the scripts in tools/voices/
# and imports them. Recording needs a key for ElevenLabs, see tools/voices/README.md.
#   tools/make_voices.sh                      every line whose recording is missing or out of date
#   tools/make_voices.sh teofila_bell_01      these once more, also if nothing has changed
#   tools/make_voices.sh --by-hand id ...     notes that a file copied there by hand says its line
#   tools/make_voices.sh --draft [id ...]     computed drafts instead of recordings, without a key
#   tools/make_voices.sh --check [id ...]     tells which recordings are out of date
set -e
cd "$(dirname "$0")/.."
. tools/common.sh
SCRIPT=tools/voices/record.py
if [ "$1" = "--draft" ]; then
	SCRIPT=tools/voices/draft.py
	shift
fi
LOG=$(mktemp)
trap 'rm -f "$LOG"' EXIT
# Not in a pipe: the exit code would be the one of the last command.
FAILED=
PYTHONDONTWRITEBYTECODE=1 blender --background --factory-startup --python-exit-code 1 --python "$SCRIPT" \
	-- "$@" >"$LOG" 2>&1 || FAILED=1
# --check ends with 1 as well when lines need attention.
if [ -n "$FAILED" ] && ! { [ "$1" = "--check" ] && grep -q 'lines need attention$' "$LOG"; }; then
	cat "$LOG" >&2
	echo "make_voices.sh: failed" >&2
	exit 1
fi
grep '^\[poltva\]' "$LOG"
[ -z "$FAILED" ] || exit 1
[ "$1" = "--check" ] || import_project
