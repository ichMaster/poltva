#!/bin/sh
# Runs the tests without a window. Exit code 0 means that all of them pass. A file that takes
# longer than LIMIT_S seconds is ended and counts as not passed: something in it waits for good.
#   tools/test.sh                        all tests, the files side by side
#   tools/test.sh water_system           one file, tests/test_water_system.gd
#   tools/test.sh water_system redirect  tests of that file with "redirect" in the name
set -u
cd "$(dirname "$0")/.."
. tools/common.sh
LOGS=$(mktemp -d)
trap 'rm -rf "$LOGS"' EXIT
LIMIT_S=${LIMIT_S:-900}
JOBS=

# The shell starts what runs side by side with Ctrl-C switched off, so all of it is ended here.
stop() {
	trap - INT TERM HUP
	for JOB in $JOBS; do
		pkill -TERM -P "$JOB"
		kill "$JOB"
	done 2>/dev/null
	exit 130
}
trap stop INT TERM HUP

run_file() { # name of the file without test_ and .gd, and part of a test name
	# The alarm stays set when Perl becomes Godot. macOS has no command "timeout".
	perl -e 'alarm shift; exec @ARGV' "$LIMIT_S" \
		godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gconfig= -gexit \
		"-gtest=res://tests/test_$1.gd" ${2:+"-gunit_test_name=$2"} >"$LOGS/$1.log" 2>&1
	STATUS=$?
	[ "$STATUS" -ne 142 ] || echo "test.sh: ended after $LIMIT_S s" >>"$LOGS/$1.log"
	# GUT ends with 0 when a file cannot be loaded and when it runs no test at all.
	grep -q 'Failed to load script' "$LOGS/$1.log" && STATUS=1
	PASSED=$(sed -n 's/^Passing Tests *\([0-9]*\).*/\1/p' "$LOGS/$1.log")
	FAILED=$(sed -n 's/^Failing Tests *\([0-9]*\).*/\1/p' "$LOGS/$1.log")
	[ $((${PASSED:-0} + ${FAILED:-0})) -gt 0 ] || STATUS=1
	# A test without an assertion proves nothing, and a pending one has not run.
	grep -q '^Risky/Pending' "$LOGS/$1.log" && STATUS=1
	echo "$STATUS ${PASSED:-0} ${FAILED:-0} $1" >"$LOGS/$1.result"
}

if [ $# -gt 0 ] && [ ! -f "tests/test_$1.gd" ]; then
	echo "test.sh: there is no tests/test_$1.gd" >&2
	exit 1
fi
import_project || exit 1
if [ $# -gt 0 ]; then
	run_file "$@"
	cat "$LOGS/$1.log"
else
	if find tests -mindepth 2 -name 'test_*.gd' | grep -q .; then
		echo "test.sh: tests in subfolders of tests/ are not run" >&2
		exit 1
	fi
	for FILE in tests/test_*.gd; do
		NAME=${FILE#tests/test_}
		run_file "${NAME%.gd}" &
		JOBS="$JOBS $!"
	done
	wait
	if [ "$(ls tests/test_*.gd | wc -l)" -ne "$(ls "$LOGS"/*.result | wc -l)" ]; then
		echo "test.sh: a test file gave no result" >&2
		exit 1
	fi
	for RESULT in "$LOGS"/*.result; do
		read -r STATUS PASSED FAILED NAME <"$RESULT"
		[ "$STATUS" -eq 0 ] || cat "$LOGS/$NAME.log"
	done
fi
cat "$LOGS"/*.result | awk '
	{ passed += $2; failed += $3; if ($1 != 0) { bad = bad " " $4 } }
	END {
		printf "\n%d files, %d tests passed, %d failed\n", NR, passed, failed
		if (bad != "") { print "NOT PASSED:" bad; exit 1 }
	}'
