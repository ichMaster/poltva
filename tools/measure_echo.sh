#!/bin/sh
# Measures the echo of each zone without a window and prints a table: how long the echo lasts, how
# much weaker it is than the sound itself, and the time of a real room of that size.
#   tools/measure_echo.sh            the table
#   tools/measure_echo.sh <folder>   also decay.csv with the fall of each echo, and a recorded
#                                    line with the echo of each zone as WAV files to listen to
# Exit code 0 means that all of it succeeded.
set -e
FOLDER=
if [ -n "$1" ]; then
	mkdir -p "$1"
	FOLDER=$(cd "$1" && pwd)
fi
cd "$(dirname "$0")/.."
. tools/common.sh
import_project
LOG=$(mktemp)
trap 'rm -f "$LOG"' EXIT
STATUS=0
# The engine mixes at the pace of the clock, so this takes a quarter of a minute. The alarm ends a
# run whose script could not be loaded; it stays set when Perl becomes Godot.
perl -e 'alarm shift; exec @ARGV' 180 godot --headless --path . res://tools/sounds/measure_echo.tscn \
	-- ${FOLDER:+"--folder=$FOLDER"} >"$LOG" 2>&1 || STATUS=$?
if [ "$STATUS" -ne 0 ] || grep -q 'ERROR' "$LOG"; then
	cat "$LOG" >&2
	echo "measure_echo.sh: failed" >&2
	exit 1
fi
grep '^\[echo\]' "$LOG"
