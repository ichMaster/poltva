#!/bin/sh
# Measures the release build build/Poltva.app against the limits of specification/Roadmap.md: the
# hall (criteria 0.2, 0.3 and 0.5), all zones (criterion 5.4), and long runs (criterion C-3).
#   tools/measure.sh [--seconds N] [--viewpoint 1-5|tour] [--water drought|working|surge]
#                    [--warmup N] [--out file] [--first-start] [--lamp]
#       Runs the app twice, each time for the full time and through the same viewpoints:
#       1. In a window with vertical sync, as the player sees the game: how long the pictures
#          stay on the screen, crowd, physics, other logic, memory and loading. At each
#          viewpoint at most 1 % of the pictures may stay for longer than 1/60 s. The GPU has
#          pauses there and macOS lowers its clock, so its time is reported but not judged.
#       2. With GODOT_MTL_OFF_SCREEN=1: graphics only. Godot presents one frame per second,
#          so the GPU has no pauses and keeps its full clock. If the GPU has pauses all the
#          same, the graphics count as not measured. The limit applies to the time from the
#          start of a frame's first command buffer to the end of its last, as the average over
#          the viewpoints, each with equal weight.
#       Writes one result for both to build/measure.json. Next to it are the result of run 1,
#       measure.window.json, and the logs, measure.window.log and measure.graphics.log.
#       Exit code 0: every limit is kept. 2: a limit is missed. 1: anything else, which is
#       - an error, or something that could not be measured;
#       - a result that does not count for the criteria, whether it keeps the limits or not:
#         less than 60 s or 5 s of warm-up, only one viewpoint, another water state than
#         working, or a build that is older than its sources. The report is still complete
#         and gives the reasons, so a short run is good for a quick look;
#       - a log with an error or a warning. The result is then in measure.invalid.json.
#       A run during which the screen is locked, or shows a screen saver, does not count: macOS
#       then shows no pictures, and the frames come at another pace.
#       With --water surge the lamps stay in the bright phase of the surge for the whole run,
#       because it costs the most. Without that they fail after some seconds.
#       With --first-start it removes the shader caches of the app before run 1, so that the
#       loading time is the one of a Mac that has never run this build. The report says next
#       to the loading time whether it was measured like this.
#       The report also says how much of the GPU other programs used during the runs, and how long
#       the GPU worked for this app per frame. It comes from the sums that macOS keeps for every
#       program and is not judged: the limit applies to the time from start to end, which other
#       programs make longer.
#       With --lamp the camera carries the lit lamp of the player, which takes the place of one
#       shadow of the station. This does not count for the criteria either.
#   tools/measure.sh --zones [1,2,...] [--seconds N] [--warmup N] [--out file] [--first-start]
#       The same two runs through viewpoints in all zones, each in a state of the water in which
#       a player is there. Which ones is in "measured" of level/zone_viewpoints.json. Each is
#       measured for --seconds, 10 if it is not given. The water changes at once between them, with
#       4 s to settle. In zones 1 and 5 the lamp of the player is lit. The limits of the late
#       pictures and of the graphics apply to each zone in each state. The result is in
#       build/zones.json. With numbers behind --zones only these zones are measured, for a quick
#       look, which does not count. The whole measurement takes about 8 minutes.
#   tools/measure.sh --walk [--zones 1,2,...] [--warmup N] [--out file] [--first-start]
#       One run in a window in which the camera runs along the way of the story through all zones,
#       "walk" in level/zone_viewpoints.json, in about 3 minutes. It finds what standing pictures
#       do not show: the stutter when something appears, is loaded or needs a new shader. At most
#       1 % of the pictures of a zone may be late, and the report names the longest frames and
#       where they happened. A long frame that comes back at the same place in another run
#       belongs to the game. With --first-start the shaders are not in the cache of macOS yet. The
#       result is in build/walk.json.
#       Exit codes for --zones and --walk are as above. With --debug they use the installed Godot
#       and the project instead of the build, to try out the tool itself; that never counts.
#   tools/measure.sh --frames [--no-vsync] [--empty] [--seconds N] [--viewpoint ...] [--water ...]
#       Only run 1, for a closer look, also with --zones. It never counts for the criteria, so
#       the exit code is 1. With --empty the camera draws nothing. With --no-vsync the app does
#       not wait for the screen. It then draws faster than macOS takes its pictures and waits for
#       a free one, so an empty picture has long frames too. The result is in build/frames.json.
#   tools/measure.sh --soak minutes [--debug] [--out file]
#       One run of that length in a window with vertical sync, through all viewpoints and
#       water states. It fails if the log holds an error or a warning (criterion C-3). The
#       result is in build/soak.json, or build/soak.debug.json, and the log next to it. A
#       release build does not report every script error: it returns nothing for an index out
#       of range and ends without a message when a method is called on null. So C-3 needs
#       another run with --debug, which uses the installed Godot instead of the build.
#       Exit code 0: passed. 2: failed. 1: an error, or a run that proves nothing: less than
#       5 minutes, frames that were not drawn, or a build that is older than its sources.
set -u
CALLER=$PWD
cd "$(dirname "$0")/.."

. tools/common.sh

fail() {
	echo "measure.sh: $1" >&2
	exit 1
}

APP=build/Poltva.app
SECONDS_TO_MEASURE=
WARMUP=5
VIEWPOINT=tour
WATER=
OUT=
SOAK=
DEBUG=
FIRST_START=
FRAMES=
NO_VSYNC=
EMPTY=
LAMP=
ZONES=
WALK=
while [ $# -gt 0 ]; do
	if [ "$1" = --debug ]; then
		DEBUG=1
		shift
		continue
	fi
	if [ "$1" = --lamp ]; then
		LAMP=1
		shift
		continue
	fi
	if [ "$1" = --walk ]; then
		WALK=1
		shift
		continue
	fi
	if [ "$1" = --zones ]; then
		ZONES=all
		shift
		case ${1:-} in
			[!-]*)
				ZONES=$1
				shift
				;;
		esac
		continue
	fi
	if [ "$1" = --first-start ]; then
		FIRST_START=1
		shift
		continue
	fi
	case $1 in
		--frames) FRAMES=1 ;;
		--no-vsync) NO_VSYNC=1 ;;
		--empty) EMPTY=1 ;;
	esac
	case $1 in
		--frames | --no-vsync | --empty)
			shift
			continue
			;;
	esac
	[ $# -ge 2 ] || fail "$1 needs a value"
	case $1 in
		--seconds) SECONDS_TO_MEASURE=$2 ;;
		--warmup) WARMUP=$2 ;;
		--viewpoint) VIEWPOINT=$2 ;;
		--water) WATER=$2 ;;
		--out) case $2 in /*) OUT=$2 ;; *) OUT=$CALLER/$2 ;; esac ;;
		--soak) SOAK=$2 ;;
		*) fail "unknown option $1" ;;
	esac
	shift 2
done
if [ -n "$ZONES$WALK" ]; then
	echo "${ZONES:-all}" | grep -qE '^(all|[1-7](,[1-7])*)$' ||
		fail "--zones takes numbers from 1 to 7, such as 5,6, not $ZONES"
	[ "$VIEWPOINT$WATER$SOAK$EMPTY" = tour ] ||
		fail "--zones and --walk have viewpoints and water of their own, so --viewpoint, --water, --soak and --empty do not fit"
	[ -z "$WALK" ] || [ -z "$SECONDS_TO_MEASURE$FRAMES" ] ||
		fail "--walk is one run in a window whose time comes from the way, so --seconds and --frames do not fit"
fi
if [ -n "$SOAK" ]; then
	SECONDS_TO_MEASURE=$(awk -v m="$SOAK" 'BEGIN { print m * 60 }')
	WATER=all
	[ "$VIEWPOINT" = tour ] || fail "a soak run goes through all viewpoints"
fi
# In --zones this is the time of each viewpoint.
[ -n "$SECONDS_TO_MEASURE" ] || SECONDS_TO_MEASURE=$([ -n "$ZONES" ] && echo 10 || echo 60)
[ -n "$FRAMES" ] || [ -z "$NO_VSYNC$EMPTY" ] || fail "--no-vsync and --empty need --frames"
[ -z "$FRAMES" ] || [ -z "$SOAK$DEBUG" ] || fail "--frames cannot be a soak run"
if [ -z "$OUT" ]; then
	OUT=build/measure.json
	[ -z "$ZONES" ] || OUT=build/zones.json
	[ -z "$WALK" ] || OUT=build/walk.json
	[ -z "$FRAMES" ] || OUT=build/frames.json
	[ -z "$SOAK" ] || OUT=build/soak${DEBUG:+.debug}.json
fi
case $OUT in
	*.json) ;;
	*) fail "the name of the result must end in .json" ;;
esac
awk -v s="$SECONDS_TO_MEASURE" -v w="$WARMUP" 'BEGIN { exit !(s + 0 > 0 && w + 0 >= 0) }' ||
	fail "the times must be numbers, and the measured time above zero"

# Before anything is removed, so that a refused start leaves the older result in place.
LOCKED=
! ioreg -n Root -d1 | grep -q '"CGSSessionScreenIsLocked"=Yes' || LOCKED=1
[ -z "$LOCKED" ] || [ -n "$SOAK" ] || fail "the screen is locked, so no picture would be shown"

if [ -n "$DEBUG" ]; then
	BINARY=$(command -v godot) || fail "there is no godot program"
	import_project || exit 1
else
	BINARY=$(ls "$APP"/Contents/MacOS/* 2>/dev/null | head -1)
	[ -x "$BINARY" ] || fail "there is no $APP; build it with tools/build.sh"
	# The Finder gives the app this setting from its Info.plist. The app is started directly
	# here, so it has to be passed on, or the first start would load another way.
	STRATEGY=$(/usr/libexec/PlistBuddy -c "Print LSEnvironment:GODOT_MTL_SHADER_LOAD_STRATEGY" \
		"$APP/Contents/Info.plist" 2>/dev/null) &&
		export GODOT_MTL_SHADER_LOAD_STRATEGY="$STRATEGY"
fi
if [ -n "$FIRST_START" ]; then
	BUNDLE=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$APP/Contents/Info.plist") &&
		[ -n "$BUNDLE" ] || fail "cannot read the identifier of $APP"
	rm -rf "$(getconf DARWIN_USER_CACHE_DIR)$BUNDLE" \
		"$HOME/Library/Application Support/Godot/app_userdata/Poltva/shader_cache" \
		"$HOME/Library/Application Support/Godot/app_userdata/Poltva/vulkan"
fi
mkdir -p build "$(dirname "$OUT")" || exit 1
OUT=$(cd "$(dirname "$OUT")" && pwd)/$(basename "$OUT")
FILES=${OUT%.json}
# An older result must not look like the result of a run that broke off.
for RUN in "$FILES" "$FILES.window" "$FILES.graphics"; do
	rm -f "$RUN.json" "$RUN.log" "$RUN.memory" "$RUN.gpu" "$RUN.shown" "$RUN.use"
done
rm -f "$OUT" "$FILES.invalid.json"

OLD=
if [ -n "$DEBUG" ]; then
	REVISION=$(git rev-parse --short HEAD 2>/dev/null)
	[ -z "$(git status --porcelain 2>/dev/null)" ] || REVISION="$REVISION with changes"
else
	[ -f "$BUILT" ] || fail "$APP is not complete; build it with tools/build.sh"
	REVISION=$(sed -n 1p "$BUILT")
	OLD=$(why_build_is_old)
fi

INSERT=
if [ -z "$SOAK" ]; then
	# The engine has no GPU times on Metal, so a small library asks Metal for them.
	HOOK=build/frame_gpu_hook.dylib
	if xcode-select -p >/dev/null 2>&1 && [ ! "$HOOK" -nt tools/probe/frame_gpu_hook.m ]; then
		clang -dynamiclib -fobjc-arc -O2 -arch arm64 -framework Foundation -framework Metal \
			-framework QuartzCore -framework IOKit \
			-o "$HOOK" tools/probe/frame_gpu_hook.m || fail "cannot build $HOOK"
	fi
	if [ "$HOOK" -nt tools/probe/frame_gpu_hook.m ]; then
		INSERT=$PWD/$HOOK
	else
		echo "measure.sh: no clang to build $HOOK, so GPU times will be missing" >&2
	fi
fi

PID=
trap 'kill $PID 2>/dev/null; exit 1' INT TERM HUP

# Runs the app once and waits for its end. $1 is the path of the log and the samples of this
# run without an extension, $2 the result, $3 the value of GODOT_MTL_OFF_SCREEN, and the rest
# are more arguments for the app. Leaves the exit code in STATUS, the log in LOG and the
# number of its lines with errors or warnings in FOUND.
run_app() {
	LOG=$1.log
	MEMORY=$1.memory
	GPU_LOG=$1.gpu
	USE_LOG=$1.use
	RESULT=$2
	OFF_SCREEN=$3
	SHOWN_LOG=
	[ -z "$INSERT" ] || [ "$OFF_SCREEN" = 1 ] || SHOWN_LOG=$1.shown
	shift 3
	[ -n "$WALK" ] || set -- "$@" "--measure-seconds=$SECONDS_TO_MEASURE"
	[ -z "$ZONES" ] || set -- "$@" "--measure-zones=$ZONES"
	[ -z "$WALK" ] || set -- "$@" --measure-walk=1
	set -- "--measure=$RESULT" "--measure-warmup=$WARMUP" "--measure-viewpoint=$VIEWPOINT" \
		"--measure-memory=$MEMORY" "--measure-revision=$REVISION" "$@"
	[ -z "$WATER" ] || set -- "$@" "--measure-water=$WATER"
	[ -z "$LAMP" ] || set -- "$@" --measure-lamp=1
	[ -z "$INSERT" ] || set -- "$@" "--measure-gpu-log=$GPU_LOG" "--measure-gpu-use-log=$USE_LOG"
	[ -z "$SHOWN_LOG" ] || set -- "$@" "--measure-shown-log=$SHOWN_LOG"
	[ -z "$OLD" ] || set -- "$@" "--measure-invalid=$OLD"
	# Other programs on the GPU make its times longer, and the load averages do not show them.
	GPU_USE=$(for _ in 1 2 3 4 5; do
		ioreg -r -d 1 -w 0 -c IOAccelerator | grep -o '"Device Utilization %"=[0-9]*'
		sleep 0.3
	done | awk -F= '{ sum += $2; count++ } END { printf "%d", count ? sum / count : 0 }')
	[ "$GPU_USE" -le 25 ] ||
		set -- "$@" "--measure-warning=other programs used $GPU_USE % of the GPU before the start"
	set -- -- "$@"
	[ -z "$DEBUG" ] || set -- --path "$PWD" "$@"

	# Taken before the start, so the time of loading is never too short.
	LAUNCHED=$(perl -MTime::HiRes=time -e 'printf "%.3f", time')
	GODOT_MTL_OFF_SCREEN=$OFF_SCREEN FRAME_GPU_LOG=$GPU_LOG FRAME_USE_LOG=$USE_LOG \
		FRAME_SHOWN_LOG=$SHOWN_LOG DYLD_INSERT_LIBRARIES=$INSERT \
		"$BINARY" "$@" "--measure-launched=$LAUNCHED" >"$LOG" 2>&1 &
	PID=$!
	# The display must stay on, or macOS draws nothing.
	caffeinate -d -i -w $PID &
	# Settling after moves and reading the results take time as well. There is room for 30
	# viewpoints in the zones, and for a walk of 5 minutes.
	LONGEST=$(awk -v s="$SECONDS_TO_MEASURE" -v w="$WARMUP" -v zones="$ZONES" -v walk="$WALK" \
		'BEGIN { printf "%d", (walk ? 300 : zones ? (s + 2) * 30 : s) * 1.2 + w + 120 }')
	WAITED=0
	while kill -0 $PID 2>/dev/null; do
		ps -o rss= -p $PID >>"$MEMORY"
		sleep 1
		WAITED=$((WAITED + 1))
		if [ $WAITED -gt "$LONGEST" ]; then
			echo "measure.sh: the app did not end in time" >&2
			kill -9 $PID
		fi
	done
	wait $PID
	STATUS=$?
	PID=

	if [ ! -s "$RESULT" ] || [ $STATUS -gt 2 ]; then
		tail -n 60 "$LOG"
		[ -s "$RESULT" ] || fail "the app ended with code $STATUS and without a result; see $LOG"
		fail "the app broke off with code $STATUS after the measurement; see $LOG"
	fi
	FOUND=$(grep -c -E 'ERROR|WARNING' "$LOG")
}

if [ -n "$SOAK" ]; then
	run_app "$FILES" "$OUT" 0 --measure-vsync=1 ${FIRST_START:+--measure-first-start=1}
	tail -n 60 "$LOG"
	if [ "$FOUND" -gt 0 ]; then
		echo "Soak run FAILED: $FOUND lines with errors or warnings in $LOG"
		exit 2
	fi
	[ -z "$OLD" ] || fail "no errors or warnings in $LOG, but $OLD"
	UNDRAWN=$(sed -n 's/.*"undrawn_frames": *\([0-9]*\).*/\1/p' "$OUT" | head -1)
	[ "$UNDRAWN" = 0 ] || fail "no errors or warnings in $LOG, but ${UNDRAWN:-some} frames were not drawn"
	awk -v m="$SOAK" 'BEGIN { exit !(m >= 5) }' ||
		fail "no errors or warnings in $LOG, but criterion C-3 asks for 5 minutes"
	echo "Soak run passed: $SOAK minutes without errors or warnings in $LOG"
	[ -z "$LOCKED" ] || echo "The screen was locked: everything was drawn, but nothing was shown"
	[ -n "$DEBUG" ] || echo "Script errors that a release build hides need another run with --debug"
	exit 0
fi

# Leaves no result that says "pass" if a log holds errors or warnings: a shader that does not
# compile leaves its surfaces out of the picture, and the times look better than they are.
check_log() {
	[ "$FOUND" -gt 0 ] || return 0
	grep -E 'ERROR|WARNING' "$LOG" | head -20
	mv "$RESULT" "$FILES.invalid.json"
	fail "$FOUND lines with errors or warnings in $LOG, so the result is not valid; it is in $FILES.invalid.json"
}

if [ -n "$FRAMES" ]; then
	VSYNC=1
	[ -z "$NO_VSYNC" ] || VSYNC=0
	run_app "$FILES" "$OUT" 0 ${FIRST_START:+--measure-first-start=1} \
		"--measure-vsync=$VSYNC" ${EMPTY:+--measure-empty=1} \
		"--measure-invalid=only the run in a window was made"
	tail -n 200 "$LOG"
	check_log
	exit $STATUS
fi

if [ -n "$WALK" ]; then
	echo "One run in a window: the camera runs through the level"
	run_app "$FILES" "$OUT" 0 --measure-vsync=1 ${FIRST_START:+--measure-first-start=1}
	tail -n 100 "$LOG"
	check_log
	exit $STATUS
fi

echo "Run 1 of 2, in a window: everything but the graphics"
run_app "$FILES.window" "$FILES.window.json" 0 --measure-vsync=1 \
	${FIRST_START:+--measure-first-start=1}
check_log
# Lets the use of the GPU by run 1 fade before the use by other programs is measured.
sleep 3
echo "Run 2 of 2, without presenting: the graphics"
run_app "$FILES.graphics" "$OUT" 1 "--measure-window=$FILES.window.json"
tail -n 200 "$LOG"
check_log
exit $STATUS
