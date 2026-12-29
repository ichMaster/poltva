"""Writes all lines and all texts of the screen in both languages beside each other, to be read
by a person: python3 tools/voices/side_by_side.py > phases/phase-6/lines.md
"""

import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[2]
NAMES = {
    "myroslava": "Myroslava", "teofila": "Teofila", "hnat": "Hnat Tseholka", "yurchyk": "Yurchyk",
    "ostap": "Ostap", "guard": "The guard", "sych": "Sych", "resident_1": "Resident 1",
    "resident_2": "Resident 2", "resident_3": "Resident 3", "resident_4": "Resident 4",
}
KINDS = {
    "event": "Lines of events",
    "aside": "What Myroslava says to herself",
    "rumour": "Rumours",
    "whisper": "Whispers about the drought",
}
ENTRY = re.compile(r'^msgid "([A-Z_0-9]+)"\n((?:msgid_plural .*\n)?(?:msgstr.*\n(?:".*"\n)*)+)', re.M)
STRING = re.compile(r'^(?:msgstr(?:\[\d\])? )?"(.*)"$', re.M)


def cell(text: str) -> str:
    return text.replace("\\n", " ").replace('\\"', '"').replace("|", "\\|")


def table(lines: list[dict]) -> None:
    print("| Id | Who | Ukrainian | English |\n| --- | --- | --- | --- |")
    for line in lines:
        print(f"| `{line['id']}` | {NAMES[line['speaker']]} | {cell(line['text_uk'])} | {cell(line['text_en'])} |")
    print()


def screen_texts(language: str) -> dict[str, str]:
    source = (ROOT / "texts" / f"{language}.po").read_text(encoding="utf-8")
    return {key: " / ".join(filter(None, STRING.findall(body))) for key, body in ENTRY.findall(source)}


def main() -> None:
    lines = json.loads((ROOT / "data" / "lines.json").read_text(encoding="utf-8"))
    talks = json.loads((ROOT / "data" / "talks.json").read_text(encoding="utf-8"))
    by_id = {line["id"]: line for line in lines}
    print("# All texts of the game in both languages\n")
    print("Made by `tools/voices/side_by_side.py` from `data/lines.json`, `data/talks.json` and `texts/`. "
          "To change a line, name its id.\n")
    print("## Conversations\n")
    for talk in talks:
        print(f"### `{talk['id']}`\n")
        table([by_id[id_] for id_ in talk["lines"]])
        for answer in talk.get("answers", []):
            print(f"Answer: {answer['text_uk']} — {answer['text_en']}\n")
    said = {id_ for talk in talks for id_ in talk["lines"]}
    rest = [line for line in lines if line["id"] not in said]
    for kind in ["talk", *KINDS]:
        chosen = [line for line in rest if line["kind"] == kind]
        if chosen:
            print(f"## {KINDS.get(kind, 'Other lines of conversations')}\n")
            table(chosen)
    print("## Texts of the screen\n\n| Key | Ukrainian | English |\n| --- | --- | --- |")
    english = screen_texts("en")
    for key, text in screen_texts("uk").items():
        print(f"| `{key}` | {cell(text)} | {cell(english[key])} |")


if __name__ == "__main__":
    main()
