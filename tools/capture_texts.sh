#!/bin/sh
# Takes pictures of everything that shows a text, in Ukrainian and English and in the three sizes of the subtitles:
# menus, questions, settings, loading, credits, the introduction, prompts, notes, captions, subtitles, answers, quick
# settings, the list of keys, the maps, the signs, the pause and the end. A window opens for it, about a minute for
# both languages, and closes by itself. The saved game and the settings of the player are neither read nor changed.
#   tools/capture_texts.sh <folder>                    all of them, into <folder>/uk_100/ and so on
#   tools/capture_texts.sh <folder> --languages=en --sizes=1.5
#   tools/capture_texts.sh <folder> --screens=pause,settings    whose names hold one of these words
#   tools/capture_texts.sh <folder> --all              also every prompt and every caption
# With ffmpeg there are sheets as well, twelve pictures on each: <folder>/sheet_uk_100_01.jpg and so on.
# In the end it says in words which text is cut off, covers another one, a button or the edge of its plate, or leaves
# the window. Exit code 0 means that there is no such text and that the log holds no error.
set -e
if [ -z "$1" ] || [ "${1#--}" != "$1" ]; then
	echo "Usage: tools/capture_texts.sh <folder> [--languages=uk,en] [--sizes=1,1.25,1.5] [--screens=words] [--all]" >&2
	exit 1
fi
mkdir -p "$1"
FOLDER=$(cd "$1" && pwd)
shift
cd "$(dirname "$0")/.."
. tools/common.sh
import_project
rm -f "$FOLDER"/sheet_*.jpg "$FOLDER"/uk_*/[ab][0-9]*.jpg "$FOLDER"/en_*/[ab][0-9]*.jpg
LOG=$(mktemp)
trap 'rm -f "$LOG"' EXIT
STATUS=0
# The alarm ends a run whose script could not be loaded: nothing would close its window.
perl -e 'alarm shift; exec @ARGV' 600 godot --path . --windowed --resolution 1920x1080 --disable-vsync \
	--audio-driver Dummy res://tests/capture_texts.tscn -- "--folder=$FOLDER" "$@" >"$LOG" 2>&1 || STATUS=$?
# What the engine says after that row is about variables of scripts that live until the program ends.
SAID=$(sed '/^[0-9]* pictures in /q' "$LOG")
echo "$SAID"
if command -v ffmpeg >/dev/null; then
	for PICTURES in "$FOLDER"/uk_* "$FOLDER"/en_*; do
		ls "$PICTURES"/*.jpg >/dev/null 2>&1 || continue
		ffmpeg -loglevel error -y -pattern_type glob -i "$PICTURES/*.jpg" -vf "scale=960:-1,tile=3x4:padding=6:color=gray" \
			-q:v 3 "$FOLDER/sheet_$(basename "$PICTURES")_%02d.jpg"
	done
fi
if echo "$SAID" | grep -q -E 'ERROR|WARNING'; then
	echo "capture_texts.sh: the log holds errors or warnings" >&2
	exit 1
fi
exit $STATUS
