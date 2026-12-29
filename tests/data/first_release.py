"""Writes tests/data/first_release.json: what the Ukrainian version of release 1.0.0 says.

    python3 tests/data/first_release.py

Everything is taken from the tag in git and nothing from the files of today, so the result is always the
same. tests/test_first_release.gd compares it with the game. There is no reason to run this again, unless
the test needs something else of the release.

The other file here, first_release_screens.json, holds what the screens of 1.0.0 showed. It was made by the
game of that release itself: see tests/data/README.md.
"""

import fnmatch
import hashlib
import json
import pathlib
import re
import subprocess

TAG = "v1.0.0"
HERE = pathlib.Path(__file__).resolve().parent
CYRILLIC = re.compile("[\u0400-\u052f]")
SCRIPT_STRINGS = re.compile(
    r'#[^\n]*|"""((?:[^\\]|\\[\s\S])*?)"""|"((?:[^"\\\n]|\\[\s\S])*)"|' r"'((?:[^'\\\n]|\\[\s\S])*)'")
SCENE_STRINGS = re.compile(r'"((?:[^"\\]|\\[\s\S])*)"')


def git(*arguments):
    return subprocess.run(["git", *arguments], cwd=HERE, check=True, capture_output=True).stdout


def at_tag(path):
    return git("show", f"{TAG}:{path}")


def left_out_of_app():
    """The folders and files that the build of the release did not hold."""
    return re.search(r'^exclude_filter="(.*)"$', at_tag("export_presets.cfg").decode(), re.M)[1].split(",")


def texts_of(paths):
    """Every string with a Ukrainian letter in the scripts, scenes and resources of the app, by file."""
    left_out = left_out_of_app()
    found = {}
    for path in paths:
        if not path.endswith((".gd", ".tscn", ".tres")) or any(fnmatch.fnmatch(path, one) for one in left_out):
            continue
        pattern = SCRIPT_STRINGS if path.endswith(".gd") else SCENE_STRINGS
        for match in pattern.finditer(at_tag(path).decode()):
            text = next((group for group in match.groups() if group), "")
            text = text.replace(r"\n", "\n").replace(r"\"", '"')
            if CYRILLIC.search(text) and text not in found.setdefault(path, []):
                found[path].append(text)
    return {path: texts for path, texts in found.items() if texts}


def main():
    paths = git("ls-tree", "-r", "--name-only", "--full-tree", TAG).decode().split("\n")
    recordings = {
        pathlib.PurePath(path).stem: hashlib.sha256(at_tag(path)).hexdigest()
        for path in paths if fnmatch.fnmatch(path, "audio/voice/*.ogg")}
    release = {
        "note": "Made once with tests/data/first_release.py from the tag. Never changed by hand.",
        "release": TAG,
        "commit": git("rev-parse", TAG + "^{commit}").decode().strip(),
        "lines": json.loads(at_tag("data/lines.json")),
        "talks": json.loads(at_tag("data/talks.json")),
        "recordings": recordings,
        "texts": texts_of(paths),
    }
    parts = []
    for name, value in release.items():
        if isinstance(value, list):
            rows = ",\n".join(json.dumps(one, ensure_ascii=False) for one in value)
            parts.append(f'"{name}": [\n{rows}\n]')
        elif isinstance(value, dict):
            rows = ",\n".join(f"{json.dumps(key)}: {json.dumps(one, ensure_ascii=False)}" for key, one in value.items())
            parts.append(f'"{name}": {{\n{rows}\n}}')
        else:
            parts.append(f'"{name}": {json.dumps(value)}')
    (HERE / "first_release.json").write_text("{\n" + ",\n".join(parts) + "\n}\n", encoding="utf-8")
    print(f"{len(release['lines'])} lines, {len(release['talks'])} talks, {len(recordings)} recordings,"
          f" {sum(map(len, release['texts'].values()))} texts in {len(release['texts'])} files")


if __name__ == "__main__":
    main()
