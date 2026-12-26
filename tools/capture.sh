#!/bin/sh
# Saves pictures of the hall from the five viewpoints, 1920 x 1080, without the interface.
# Exit code 0 means that all of them were written.
#   tools/capture.sh <folder>                          working water
#   tools/capture.sh <folder> working,drought,surge    the given water states
#   tools/capture.sh --app <folder> [states]           from build/Poltva.app, not the project
#   tools/capture.sh --views z5,z6_dam <folder> [states]   the viewpoints of level/zone_viewpoints.json
#       whose names begin with one of these words; "z" means all. Without states each is taken in
#       all states in which one can be there.
# An error or a warning in the log fails as well: a shader that does not compile leaves its
# surfaces out of the pictures.
set -e
APP=
if [ "$1" = "--app" ]; then
	APP=1
	shift
fi
VIEWS=
if [ "$1" = "--views" ] && [ -n "$2" ]; then
	VIEWS=$2
	shift 2
fi
if [ -z "$1" ] || [ $# -gt 2 ]; then
	echo "Usage: tools/capture.sh [--app] [--views names] <folder> [states, such as working,drought,surge]" >&2
	exit 1
fi
mkdir -p "$1"
FOLDER=$(cd "$1" && pwd)
STATES=${2:-}
cd "$(dirname "$0")/.."
. tools/common.sh
if [ -n "$APP" ]; then
	set -- build/Poltva.app/Contents/MacOS/Poltva
	if [ ! -x "$1" ] || [ ! -f "$BUILT" ]; then
		echo "There is no complete build/Poltva.app; run tools/build.sh first" >&2
		exit 1
	fi
	OLD=$(why_build_is_old)
	if [ -n "$OLD" ]; then
		echo "$OLD; run tools/build.sh first" >&2
		exit 1
	fi
else
	import_project
	set -- godot --path .
fi
# A fixed frame length makes every run take its pictures at the same moments.
LOG=$(mktemp)
trap 'rm -f "$LOG"' EXIT
STATUS=0
# The alarm ends a run whose script could not be loaded: nothing would close its window.
perl -e 'alarm shift; exec @ARGV' 900 "$@" --windowed --resolution 1920x1080 --disable-vsync --fixed-fps 60 \
	-- "--capture=$FOLDER" ${STATES:+"--capture-states=$STATES"} ${VIEWS:+"--capture-views=$VIEWS"} >"$LOG" 2>&1 || STATUS=$?
cat "$LOG"
if grep -q -E 'ERROR|WARNING' "$LOG"; then
	echo "capture.sh: the log holds errors or warnings, so the pictures are not valid" >&2
	exit 1
fi
exit $STATUS
