"""python3 teaser/film/sound.py <file.wav>
The sound of the teaser: a piece of the song with short fades, and a few quiet effects of the game under it,
all as teaser/film/film.plan says. Needs ffmpeg."""

import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]


def main(target):
    plan = json.loads((ROOT / "teaser" / "film" / "film.plan").read_text())
    song = plan["song"]
    length = plan["shots"][-1]["to"]
    # The second verse begins there, and the film goes on without music.
    until = song["until"]
    inputs = ["-ss", str(song["from"]), "-t", str(until), "-i", str(ROOT / song["file"].removeprefix("res://"))]
    parts = [f"[0:a]aresample=48000,aformat=channel_layouts=stereo,afade=t=in:d={song['fade_in']},"
             f"afade=t=out:st={until - song['fade_out']}:d={song['fade_out']},apad=whole_dur={length}[song]"]
    names = ["[song]"]
    for k, cue in enumerate(plan["sounds"], 1):
        file = ROOT / "audio" / "effects" / (cue["file"] + ".wav")
        inputs += ["-stream_loop", "-1", "-t", str(cue["for"]), "-i", str(file)] if "for" in cue else ["-i", str(file)]
        steps = ["aresample=48000", "aformat=channel_layouts=stereo", f"volume={cue['db']}dB"]
        if "fade_in" in cue:
            steps.append(f"afade=t=in:d={cue['fade_in']}")
        if "fade_out" in cue:
            # From the end of the piece, whatever its length is.
            steps += ["areverse", f"afade=t=in:d={cue['fade_out']}", "areverse"]
        steps.append(f"adelay={round(cue['at'] * 1000)}:all=1")
        parts.append(f"[{k}:a]{','.join(steps)}[a{k}]")
        names.append(f"[a{k}]")
    # The song is quiet as it is. All of it gets the same gain, and the limiter only guards the peaks.
    parts.append(f"{''.join(names)}amix=inputs={len(names)}:normalize=0:duration=first,volume={plan['gain_db']}dB,"
                 "alimiter=limit=0.89:level=0:attack=2:release=60[out]")
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", *inputs, "-filter_complex", ";".join(parts),
                    "-map", "[out]", "-t", str(length), "-map_metadata", "-1", "-c:a", "pcm_s24le", target], check=True)


main(sys.argv[1])
