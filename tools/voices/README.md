# Voices

Every line in `data/lines.json` has a recording in `audio/voice/`, made with ElevenLabs. Ten voices were designed for this game from written descriptions. No real person was recorded or imitated. All of them speak Ukrainian without an accent: every description begins with a sentence that says so, every request names the language, and `tests/test_lines.gd` checks both.

```
tools/make_voices.sh                      # every line whose recording is missing or out of date, and the import
tools/make_voices.sh teofila_bell_01      # these once more, also if nothing has changed: a new take
tools/make_voices.sh --check [id ...]     # tells which recordings are out of date; needs no key
tools/make_voices.sh --by-hand id ...     # notes that a file copied there by hand says its line
tools/make_voices.sh --draft [id ...]     # computed drafts instead of recordings; needs no key
```

The scripts run in the Python of Blender, which has numpy and can write OGG Vorbis. The files are mono, 48 kHz.

**After texts have changed** in `data/lines.json`, `tools/make_voices.sh` without any argument records exactly the lines whose text, direction or voice is no longer that of the recording, and leaves all others as they are. `tools/make_voices.sh --check` lists them before. Then commit `audio/voice/`, `tools/voices/built.json` and `tools/voices/recordings_check.tsv` together.

## The key

Recording needs a key of an ElevenLabs account that has the voices, in a plan that allows sound with 48 kHz (Pro or higher). The script takes it from the environment variable `ELEVENLABS_API_KEY`. If that is not set, it reads a YAML file: `ELEVENLABS_KEY_FILE` is its path and `ELEVENLABS_KEY_FIELD` the name of the field, `elevenlabs_api_key` if not set. The key is never printed and belongs in no file of this repository.

Only the texts of the lines, the directions and the finished recordings are sent. A take costs half a credit for each character that is sent, which is the text with its stress signs and the direction: about 20 to 90 credits for a line, 45 on average. Most lines need one take, some up to five. All 281 lines together cost about 13,400 credits. Writing the recordings down again costs a few credits a line on top.

## What is where

| File | Holds |
| --- | --- |
| `cast.py` | The ten voices with their ids and descriptions, and how each line is said |
| `record.py` | Finds what is out of date, records it, compares it with the text |
| `eleven.py` | The three requests: the key, speaking, writing down what was said |
| `hearing.py` | Cuts and levels a recording, compares the words, measures faults |
| `built.json` | How each recording was made (`voice`, `by hand` or `draft`), the text it says and its checksum. Committed with the recordings, and `tests/test_lines.gd` compares it with the lines |
| `recordings_check.tsv` | What was heard in each recording, next to the text of the line |
| `draft.py`, `letters.py`, `melody.py`, `phones.py`, `tract.py`, `speak.py`, `speakers.py` | The computed drafts |
| `ogg.py` | Writes and reads OGG Vorbis with Blender's module `aud` |

## The text of a line

`text_uk` is the subtitle, `spoken_uk` the same text for the voice:

- The stressed vowel is followed by the sign U+0301: `Старі́ ре́чі`. Words of one syllable need no sign. The model follows it: in a trial with 16 words, each marked once rightly and once wrongly, two voices moved the stress with the sign in 29 of 32 cases.
- A star before a word makes it the strongest: `Ти *сього́дні при́йдеш?` The model gets it in capitals.

A word that is read wrongly all the same is written in phonetic letters in `cast.py`, under `SOUNDS`. The text of the line stays as it is.

How a line is said stands in `cast.py`, in English: `"ostap_crack_01": "alarmed, calling out"` in `DIRECTIONS`. A line without an entry has the usual mood of its speaker. The line before it in the talk is sent as context, but never the one after it: with that the model leaves out the end of the last word.

A change of the text, the direction or the voice makes the recording out of date.

## How a recording is made

1. `eleven_v4` speaks the line with 48 kHz.
2. The silence at the ends is cut to 0.06 and 0.09 s, what lies below 50 Hz is taken away, and the loudness is set to the same value for all lines: -18 dB in the parts with a voice.
3. `scribe_v3` writes down what it hears. The words are compared without case, punctuation, stress and spaces.
4. The length, the pauses, the noise, cut ends and the level are measured.
5. If the words differ or something is out of its limits, there is another take, up to five. The best one is kept, and its row in `recordings_check.tsv` says what is still wrong.

The comparison finds missing, added and misread words. It does not hear a wrong stress or whether a line is well played. For that someone has to listen.

## The language

Every description in `cast.py` begins with the same sentence: a native Ukrainian speaker, born and raised in Ukraine, who speaks only Ukrainian, in clear standard pronunciation, without a foreign, English or Russian accent. No description and no direction names an accent, and every request for speech states `"language_code": "uk"`.

`scribe_v3`, left to find the language itself, hears Ukrainian in all ten voices, with a probability of 0.965 to 0.989. That says little about an accent: it judges the words. Twelve proposals that were designed with a strong Russian or English accent, only to try the measure, and never saved as voices, came out the same. So the sounds were measured too, with a phone recogniser (`wav2vec2-lv-60-espeak-cv-ft`, not part of this repository), in all recordings at the times of the letters:

| Heard as in Russian | Voices of Dec 25, "slight western Ukrainian accent" | Present voices |
| --- | --- | --- |
| г as [ɡ] | 1 of 121 | 0 of 122 |
| ч soft | 38 of 106 | 2 of 103 |
| щ without its second half | 18 of 46 | 7 of 46 |
| в at the end of a syllable as [f] | 13 of 90 | 9 of 89 |
| unstressed о as а | 38 of 169 | 9 of 142 |

For every speaker the best proposal of `eleven_ttv_v4` was better in this than the best of `eleven_ttv_v3`, so all ten voices come from the former. The recogniser makes mistakes of its own, and nobody has listened yet.

## The voices

Designed on Dec 26, 2026, all with `eleven_ttv_v4`. They are in the account under the name "Poltva" and the speaker. The full descriptions, the seed and the number of the chosen proposal (from 0) are in `cast.py`; the same description gives a similar voice and not the same one, so the ids matter.

| Speaker | Who | Voice id | Seed, proposal |
| --- | --- | --- | --- |
| `myroslava` | Myroslava, the heroine | `mfHGsQrONZPxgIBicZDm` | 101, 2 |
| `teofila` | Teofila, the old bell-ringer | `KMxFr9IZAVivA1g0oi93` | 101, 0 |
| `hnat` | Hnat, head of the Masons | `wsJ5f1hLTXjJcuSd38Eb` | 104, 2 |
| `yurchyk` | Yurchyk, who sells maps | `koHgMGvRjjW0OKHAcrus` | 101, 2 |
| `ostap` | Ostap, the sluice keeper | `Dogna9wH4Dp6tapNjgZT` | 101, 2 |
| `guard` | The guard of the footbridge | `OGKFovjWJ2uMAbsi9kTw` | 101, 2 |
| `resident_1` | A woman in her forties, rumours | `JuNHsPw7Yx7XQE5GjsZD` | 101, 2 |
| `resident_2` | A man in his thirties, rumours and the seller of the rags | `Tfcu1iPvIrJjK4Lg9P68` | 101, 2 |
| `resident_3` | An old man, rumours | `KRFDhRreSPsKtaGdcecO` | 101, 0 |
| `resident_4` | A young woman, rumours | `XCbgRWDfb8ico5vPRDw0` | 101, 2 |

Yurchyk is a boy of about 12 in the story. ElevenLabs refuses to design the voice of a child, and the refusal was not worked around: his voice is that of a very young man. A real child's voice needs a recording of a person, see below.

## Licence

The recordings were made with a paid plan of ElevenLabs. Its [terms](https://elevenlabs.io/terms-of-use) allow commercial use for paying users (section 1c) and leave the rights in what was made to the user (section 4c), within the [policy on prohibited use](https://elevenlabs.io/use-policy). Recording again needs a paid plan too.

## Recordings of people

Copy the file (OGG Vorbis, mono, 48 kHz) over the one in `audio/voice/` and run `tools/make_voices.sh --by-hand <id>`. From then on it counts as final and is never replaced, unless its line is named in a call. If the text of the line changes, the test and `--check` say so.

## Drafts

`--draft` computes a recording from the text with a synthesizer written for this project. It asks nobody and costs nothing, and the words are right, but it sounds like a machine. It is there for new lines: with a draft the length of a scene can be tried before the line is recorded. A draft fails `tests/test_lines.gd` until it is replaced.
