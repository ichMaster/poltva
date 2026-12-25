# Draft voices

Every draft recording in `audio/voice/` is computed by the Python scripts in this folder from the text in `data/lines.json`. There are no recordings and no voices or code from others. The drafts are there to be understood and told apart until actors record the lines; they sound like a machine.

```
tools/make_voices.sh                      # every line whose text or voice has changed, and the import
tools/make_voices.sh teofila_bell_01      # only these
tools/make_voices.sh --check [id ...]     # measures the voices and the recordings
```

The scripts run in the Python of Blender, which has numpy. The random numbers have fixed seeds, one per line, so two runs give identical files. The files are OGG Vorbis, mono, 48 kHz.

| File | Holds |
| --- | --- |
| `build_all.py` | Reads the lines, skips what has not changed, writes the recordings |
| `letters.py` | Ukrainian spelling to sounds, stress, which word a question asks about |
| `melody.py` | Length of the sounds, pauses, pitch, loudness |
| `phones.py` | The table of the sounds: resonances, noises, lengths |
| `tract.py` | The vocal folds, the mouth and the nose as sums |
| `speak.py` | Puts it all together to samples, sets the loudness |
| `speakers.py` | The ten voices as sets of numbers |
| `ogg.py` | Writes and reads OGG Vorbis with Blender's module `aud` |
| `check.py`, `measure.py`, `picture.py` | The measurements and the pictures |
| `built.json` | What each recording was made from, its checksum and the text it says. It is committed with the recordings, and `tests/test_lines.gd` finds a line whose text has changed since |

## The text of a line

`text_uk` is the subtitle. The optional field `spoken_uk` is the same text for the voice:

- The stressed vowel is followed by the sign U+0301: `Старі́ ре́чі`. Words of one syllable need no sign. Small words such as "не", "на", "що" have no stress unless they carry the sign.
- Numbers and abbreviations are written out as they are said.
- A star before a word puts the main movement of the melody on it: `Ти *сього́дні при́йдеш?` Without a star it is the last word, in a question the word that asks or the verb.

Without `spoken_uk` the stress is guessed, and the script warns about each such word. In the sample lines more than one guess in four is wrong. It also warns if the two fields have different words.

The marks make the melody and the pauses: `,` `;` `:` `—` `.` `!` `?` `…`.

## Recordings of actors

A file in `audio/voice/` that did not come from this tool is never replaced. To put in the recording of an actor, copy it over the draft. To get the draft back, delete the file and run the script.

A change of `letters.py`, `phones.py`, `melody.py`, `tract.py`, `speak.py` or `ogg.py` makes all drafts anew; that takes less than a minute. A change of a voice makes only its lines.

## Adding a voice

Add a line to `SPEAKERS` in `speakers.py` and run `tools/make_voices.sh --check`. `tract` makes a voice smaller or larger, `pitch` higher or lower: change both together, or a woman sounds like a man who speaks high.

## What the check measures

- The sounds of some difficult words against the rules of pronunciation.
- The resonances F1 and F2 of the stressed vowels, found again in the finished sound by linear prediction, against the targets in `phones.py`. The targets are rounded values for a man, chosen so that the six vowels are well apart; published measurements of Ukrainian differ from them and from each other by 10 to 20 %. The check therefore shows that the tool does what the table says, not that the table is right.
- That similar consonants differ: с and ш, т and к, м and н and others.
- For each recording: loudness, highest peak, silence at the ends and in the pauses, sudden steps, sounds a second.

It writes a picture of every recording to `build/voices/`: time from left to right, frequency up to 8 kHz from bottom to top, with the names of the sounds. The check cannot tell whether a line is pleasant or easy to understand. Someone has to listen to it.
