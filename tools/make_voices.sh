#!/bin/sh
# Makes the recordings in audio/voice/ from data/lines.json with the scripts in tools/voices/
# and imports them. Recording needs a key for ElevenLabs, see tools/voices/README.md.
#   tools/make_voices.sh                      every line whose recording is missing or out of date; afterwards
#                                             removes the recordings of lines that are gone, and names them
#   tools/make_voices.sh teofila_bell_01      these once more, also if nothing has changed
#   tools/make_voices.sh --by-hand id ...     notes that a file copied there by hand says its line
#   tools/make_voices.sh --draft [id ...]     computed drafts for lines without a recording of their text, without a key
#   tools/make_voices.sh --check [id ...]     tells which recordings are out of date
#   tools/make_voices.sh --english ...        the same with the English recordings in audio/voice/en/, not for --draft
set -e
cd "$(dirname "$0")/.."
. tools/common.sh
SCRIPT=tools/voices/record.py
CHECK=
DRAFT=
ENGLISH=
for WORD in "$@"; do
	case $WORD in
		--check) CHECK=1 ;;
		--draft) DRAFT=1 ;;
		--english) ENGLISH=1 ;;
	esac
done
if [ -n "$DRAFT" ] && [ -n "$ENGLISH" ]; then
	echo "make_voices.sh: --draft speaks only Ukrainian" >&2
	exit 1
fi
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
if [ -n "$FAILED" ] && ! { [ -n "$CHECK" ] && grep -q 'lines need attention$' "$LOG"; }; then
	cat "$LOG" >&2
	echo "make_voices.sh: failed" >&2
	exit 1
fi
grep '^\[poltva\]' "$LOG"
[ -z "$FAILED" ] || exit 1
[ -n "$CHECK" ] || import_project
