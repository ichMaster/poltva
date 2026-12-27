#!/bin/sh
# Renders the teaser, build/teaser/Poltva-teaser.mp4: every shot of teaser/film/film.plan one after the
# other, then the texts of teaser/film/texts.plan and the sound. See teaser/README.md. A window opens for as
# long as it takes.
#   tools/make_teaser.sh                    the film: 1920x1080, 30 pictures a second
#   tools/make_teaser.sh --upright          1080x1920 for TikTok and Instagram, build/teaser/Poltva-teaser-upright.mp4
#   tools/make_teaser.sh --draft            640x360, 15 pictures a second, build/teaser/Poltva-teaser-draft.mp4
#   tools/make_teaser.sh --stills           one picture for every second, build/teaser/stills/ and stills.jpg
#   tools/make_teaser.sh --shot 07_town     only this shot, without sound, build/teaser/07_town.mp4; also with --draft or --upright
#   tools/make_teaser.sh --flood [place]    simulates the floods again (hours), or only this one: 09_wave, 10_flight ...
# The single shots wait in a folder outside the repository. TEASER_WORK names it, and then it stays, so that
# a shot, or a second of it, that is already there is not rendered again, except with --shot.
set -e
cd "$(dirname "$0")/.."
. tools/common.sh
export TERM=dumb
BUILD=build/teaser
PLACES="09_wave 09_front 10_flight 11_run 12_bridge"
SIZE=1920x1080 RATE=30 EXPOSURES=6 KIND= DRAFT= SHOT= STILLS= BITS=14M
while [ $# -gt 0 ]; do
	case $1 in
	--draft) SIZE=640x360 RATE=15 EXPOSURES=3 KIND=-draft DRAFT=yes ;;
	# Not more than 70 MB: TikTok on Android has taken no more than 72.
	--upright) SIZE=1080x1920 KIND=-upright BITS=7800k ;;
	--stills) STILLS=yes ;;
	--shot)
		SHOT=$2
		shift
		;;
	--flood)
		for place in ${2:-$PLACES}; do
			rm -rf "$BUILD/flood/$place"
			blender -b --factory-startup -P tools/blender/teaser/flood.py -- "$place" "$BUILD/flood"
		done
		exit
		;;
	*)
		sed -n '2,12p' "$0" >&2
		exit 2
		;;
	esac
	shift
done
mkdir -p "$BUILD"
touch build/.gdignore
for place in $PLACES; do
	# The files of the solver are there while another run simulates this place.
	if [ -d "$BUILD/flood/${place}_cache" ]; then
		echo "$place is being simulated, or that was broken off: then delete $BUILD/flood/${place}_cache" >&2
		[ -n "$SHOT$TEASER_WORK" ] && continue
		exit 1
	fi
	[ -d "$BUILD/flood/$place" ] || blender -b --factory-startup -P tools/blender/teaser/flood.py -- "$place" "$BUILD/flood"
done
import_project
if [ -n "$TEASER_WORK" ]; then
	WORK=$TEASER_WORK
	mkdir -p "$WORK"
else
	WORK=$(mktemp -d)
	trap 'rm -rf "$WORK"' EXIT
fi

# play <pictures a second of the engine> [arguments of film.gd]
# When other programs keep the GPU busy, Metal may give up a picture, and then all that follow. Then the run is
# started again. With PIECES it goes on behind the seconds of the shot that are there.
PIECES=
play() {
	fps=$1
	shift
	try=0
	while true; do
		godot --path . --rendering-method forward_plus --disable-vsync --resolution 480x270 --position 40,60 --fixed-fps "$fps" \
			--log-file "$WORK/godot.log" res://teaser/film/film.tscn -- "$@" >"$WORK/log" 2>&1 &
		player=$!
		touch "$WORK/well"
		while kill -0 $player 2>/dev/null; do
			grep -q 'waiting for fence' "$WORK/log" || touch "$WORK/well"
			sleep 1
			if grep -q 'waiting for fence' "$WORK/log"; then
				kill $player 2>/dev/null || true
			fi
		done
		wait $player 2>/dev/null || true
		if ! grep -q 'waiting for fence' "$WORK/log"; then
			grep -q '^teaser: ' "$WORK/log" && break
			tail -30 "$WORK/log" >&2
			exit 1
		fi
		try=$((try + 1))
		if [ $try = 40 ]; then
			echo "The GPU has given up 40 times. Is another program using it?" >&2
			exit 1
		fi
		# What was finished after that may have pictures without light.
		[ -n "$PIECES" ] && find "$WORK" -name "${PIECES##*/}.[0-9][0-9][0-9].mkv" -newer "$WORK/well" -delete
		echo "once more" >&2
	done
	grep '^again: ' "$WORK/log" >&2 || true
	if grep -q '^ERROR\|^SCRIPT ERROR' "$WORK/log"; then
		grep -A3 '^ERROR\|^SCRIPT ERROR' "$WORK/log" | head -20 >&2
	fi
}

SHOTS=${SHOT:-$(python3 -c 'import json; print(*[s["name"] for s in json.load(open("teaser/film/film.plan"))["shots"]])')}
if [ -n "$STILLS" ]; then
	mkdir -p "$BUILD/stills"
	for shot in $SHOTS; do
		times=$(python3 -c '
import json, math, sys
shot = next(s for s in json.load(open("teaser/film/film.plan"))["shots"] if s["name"] == sys.argv[1])
print(*["%.2f" % (t - shot["from"]) for t in range(math.ceil(shot["from"]), math.ceil(shot["to"]))], sep=",")' "$shot")
		play 60 --shot "$shot" --size 960x540 --rate 30 --exposures 2 --at "$times" --out "$PWD/$BUILD/stills"
	done
	ffmpeg -hide_banner -loglevel error -y -pattern_type glob -i "$BUILD/stills/*.jpg" -vf "scale=384:-1,tile=8x9" -frames:v 1 "$BUILD/stills.jpg"
	echo "Wrote $BUILD/stills.jpg"
	exit
fi

for shot in $SHOTS; do
	file="$WORK/$shot$KIND.mkv"
	[ -z "$SHOT" ] && [ -s "$file" ] && continue
	echo "$shot"
	PIECES="$WORK/$shot$KIND"
	[ -n "$SHOT" ] && rm -f "$PIECES".[0-9][0-9][0-9].mkv
	# Fast things need more moments in a picture. The plan says where.
	exposures=$EXPOSURES
	[ -z "$DRAFT" ] && exposures=$(python3 -c '
import json, sys
print(next(s for s in json.load(open("teaser/film/film.plan"))["shots"] if s["name"] == sys.argv[1]).get("exposures", sys.argv[2]))' "$shot" $EXPOSURES)
	play $((RATE * exposures)) --shot "$shot" --size $SIZE --rate $RATE --exposures "$exposures" --pieces --out "$PIECES"
	for piece in "$PIECES".[0-9][0-9][0-9].mkv; do
		echo "file '$piece'"
	done >"$WORK/pieces"
	ffmpeg -hide_banner -loglevel error -y -f concat -safe 0 -i "$WORK/pieces" -c copy "$WORK/$shot$KIND.part.mkv"
	mv "$WORK/$shot$KIND.part.mkv" "$file"
	rm -f "$PIECES".[0-9][0-9][0-9].mkv
done
for shot in $SHOTS; do
	echo "file '$WORK/$shot$KIND.mkv'"
done >"$WORK/list$KIND"

# Level 4.1 and four pictures to refer to: more of them, and old televisions and telephones do not play it.
H264="-c:v libx264 -profile:v high -level 4.1 -refs 4 -maxrate 40M -bufsize 40M -preset slow -pix_fmt yuv420p -colorspace bt709 -color_primaries bt709 -color_trc bt709"
if [ -n "$SHOT" ]; then
	ffmpeg -hide_banner -loglevel error -y -i "$WORK/$SHOT$KIND.mkv" $H264 -crf 16 -movflags +faststart "$BUILD/$SHOT$KIND.mp4"
	echo "Wrote $BUILD/$SHOT$KIND.mp4"
	exit
fi
python3 teaser/film/sound.py "$WORK/sound.wav"
# The texts lie over the finished shots, so for a new text no shot is rendered again.
length=$(python3 -c 'import json; print(json.load(open("teaser/film/film.plan"))["shots"][-1]["to"])')
if ! godot --path . --disable-vsync --resolution 480x270 --position 40,60 --fixed-fps 60 res://teaser/film/texts.tscn -- 	--size $SIZE --rate $RATE --length "$length" --out "$WORK/texts$KIND.mkv" >"$WORK/log" 2>&1 ||
	grep -q '^ERROR\|^SCRIPT ERROR' "$WORK/log" || ! grep -q '^teaser: ' "$WORK/log"; then
	tail -30 "$WORK/log" >&2
	exit 1
fi
# Where there is no text the picture stays as it is, to the last bit.
YUV="scale=out_color_matrix=bt709:out_range=tv:flags=accurate_rnd+full_chroma_int"
# Both are counted by their pictures: the times in the files are rounded, and one picture would come twice.
COUNT="settb=1/$RATE,setpts=N"
TEXTS="[2:v]$COUNT,format=gbrap,unpremultiply=inplace=1,$YUV,format=yuva420p10le[t];[0:v]$COUNT[m];[m][t]overlay=format=yuv420p10[v]"
TARGET="$BUILD/Poltva-teaser$KIND.mp4"
if [ -n "$DRAFT" ]; then
	ffmpeg -hide_banner -loglevel error -y -f concat -safe 0 -i "$WORK/list$KIND" -i "$WORK/sound.wav" -i "$WORK/texts$KIND.mkv" 		-filter_complex "$TEXTS" -map "[v]" -map 1:a -map_metadata -1 \
		$H264 -crf 20 -c:a aac -b:a 192k -movflags +faststart -shortest "$TARGET"
else
	for pass in 1 2; do
		output="-an -f null /dev/null"
		[ $pass = 2 ] && output="-map 1:a -c:a aac -b:a 256k -movflags +faststart -shortest"
		[ $pass = 2 ] && set -- "$TARGET" || set --
		ffmpeg -hide_banner -loglevel error -y -f concat -safe 0 -i "$WORK/list$KIND" -i "$WORK/sound.wav" -i "$WORK/texts$KIND.mkv" 			-filter_complex "$TEXTS" -map "[v]" -map_metadata -1 \
			$H264 -b:v $BITS -maxrate 24M -bufsize 28M -pass $pass -passlogfile "$WORK/pass" $output "$@"
	done
fi
echo "Wrote $TARGET"
