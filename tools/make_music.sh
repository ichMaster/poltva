#!/bin/sh
# Makes the music in audio/music/: asks ElevenLabs Music for takes of the pieces in
# tools/music/pieces.py, turns takes into files of the game, and measures those.
#   tools/make_music.sh --ask <folder> <piece> ... [--seed <number>] [--again]   new takes, which cost
#                                                    minutes of a paid plan; tools/music/README.md
#                                                    says where the key comes from
#   tools/make_music.sh --finish <folder> [<piece> ...]   the pieces from the takes that
#                                                    pieces.py names, and the import
#   tools/make_music.sh --check [<piece> ...]        measures the files of the game
set -e
WAY=$1
[ $# -eq 0 ] || shift
case "$WAY" in
--ask) exec python3 -B "$(dirname "$0")/music/ask.py" "$@" ;;
--finish)
	[ $# -gt 0 ] || { echo "make_music.sh: which folder holds the takes?" >&2; exit 1; }
	SCRIPT=tools/music/finish.py
	FOLDER=$(cd "$1" && pwd)
	shift
	set -- "$FOLDER" "$@"
	;;
--check) SCRIPT=tools/music/check.py ;;
*)
	sed -n '2,/^set -e/s/^# \{0,1\}//p' "$0" >&2
	exit 1
	;;
esac
cd "$(dirname "$0")/.."
. tools/common.sh
LOG=$(mktemp)
trap 'rm -f "$LOG"' EXIT
# Not in a pipe: the exit code would be the one of the last command.
PYTHONDONTWRITEBYTECODE=1 blender --background --factory-startup --python-exit-code 1 --python "$SCRIPT" -- "$@" >"$LOG" 2>&1 || {
	cat "$LOG" >&2
	echo "make_music.sh: failed" >&2
	exit 1
}
grep '^\[music\]' "$LOG"
[ "$WAY" = --check ] || import_project
