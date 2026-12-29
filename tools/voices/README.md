# Voices

Every line in `data/lines.json` has a Ukrainian recording in `audio/voice/` and an English one in `audio/voice/en/`, made with ElevenLabs. Eleven voices were designed for this game from written descriptions. No real person was recorded or imitated. They speak Ukrainian without an accent: every description begins with a sentence that says so, every request names the language, and `tests/test_lines.gd` checks both. In English six of the eleven have a Ukrainian accent, see [The English voices](#the-english-voices).

```
tools/make_voices.sh                      # every line whose recording is missing or out of date, and the import
tools/make_voices.sh teofila_bell_01      # these once more, also if nothing has changed: a new take
tools/make_voices.sh --check [id ...]     # tells which recordings are out of date; needs no key
tools/make_voices.sh --by-hand id ...     # notes that a file copied there by hand says its line
tools/make_voices.sh --draft [id ...]     # computed drafts instead of recordings; needs no key; only Ukrainian
tools/make_voices.sh --english ...        # the same for the English recordings: alone, with ids, --check or --by-hand
```

The scripts run in the Python of Blender, which has numpy and can write OGG Vorbis. The files are mono, 48 kHz.

**After texts have changed** in `data/lines.json`, `tools/make_voices.sh` without any argument records exactly the lines whose text, direction or voice is no longer that of the recording, and leaves all others as they are. `tools/make_voices.sh --check` lists them before. Then commit `audio/voice/`, `tools/voices/built.json` and `tools/voices/recordings_check.tsv` together. With `--english` the same holds for the English texts, `audio/voice/en/`, `built_en.json` and `recordings_check_en.tsv`. Neither call touches the recordings of the other language.

## The key

Recording needs a key of an ElevenLabs account that has the voices, in a plan that allows sound with 48 kHz (Pro or higher). The script takes it from the environment variable `ELEVENLABS_API_KEY`. If that is not set, it reads a YAML file: `ELEVENLABS_KEY_FILE` is its path and `ELEVENLABS_KEY_FIELD` the name of the field, `elevenlabs_api_key` if not set. The key is never printed and belongs in no file of this repository.

Only the texts of the lines, the directions and the finished recordings are sent. A take costs half a credit for each character that is sent, which is the text with its stress signs and the directions. Every line gets at least three takes, to choose from, and a calm one at least four. All 358 lines together cost about 50,000 credits in Ukrainian and about 70,000 in English, where a line with an accent costs more, because the accent is sent with every direction. Writing the recordings down again is included in that.

## What is where

| File | Holds |
| --- | --- |
| `cast.py` | The eleven voices with their ids and descriptions, how each line is said and where it changes, and how loud it is |
| `record.py` | Finds what is out of date, records it, compares it with the text |
| `english.py` | The accent of the English lines, who has none, and the comparison of English words by their sound |
| `sounds_en.txt` | The sounds of every English word in the lines |
| `turns_en_talks.py`, `turns_en_others.py` | Where the feeling changes in the English lines, like `TURNS` in `cast.py` |
| `eleven.py` | The three requests: the key, speaking, writing down what was said |
| `hearing.py` | Cuts and levels a recording, compares the words, measures faults |
| `built.json` | How each recording was made (`voice`, `by hand` or `draft`), the text it says and its checksum. Committed with the recordings, and `tests/test_lines.gd` compares it with the lines |
| `recordings_check.tsv` | What was heard in each recording, next to the text of the line |
| `built_en.json`, `recordings_check_en.tsv` | The same two for the English recordings |
| `test_english.py` | Tests of `english.py` and of the choice between takes, run by `tests/test_voice_tools.gd`. They ask nobody |
| `draft.py`, `letters.py`, `melody.py`, `phones.py`, `tract.py`, `speak.py`, `speakers.py` | The computed drafts |
| `ogg.py` | Writes and reads OGG Vorbis with Blender's module `aud` |

## The text of a line

`text_uk` is the subtitle, `spoken_uk` the same text for the voice:

- The stressed vowel is followed by the sign U+0301: `Старі́ ре́чі`. Words of one syllable need no sign. The model follows it: in a trial with 16 words, each marked once rightly and once wrongly, two voices moved the stress with the sign in 29 of 32 cases.
- A star before a word makes it the strongest: `Ти *сього́дні при́йдеш?` The model gets it in capitals.

A word that is read wrongly all the same is written in phonetic letters in `cast.py`, under `SOUNDS` (at present there is none). The text of the line stays as it is.

How a line is said stands in `cast.py`, in English. `DIRECTIONS` holds how it begins, and `TURNS` the words before which the feeling changes and how it goes on:

```
"yurchyk_surge_01": "shouting over rushing water"
"yurchyk_surge_01": (("Я мокрий", "starts laughing, shivering"), ("а мапи", "laughs harder")),
```

The model gets `[shouting over rushing water] Мапи сухі! [starts laughing, shivering] Я мокрий, як щур, [laughs harder] а мапи сухі!`. A new line without a direction has the usual mood of its speaker. Laughter, sighs, coughs and the like have no subtitle, and the listener does not count them as a fault: the words for them are listed in `HEARD`. The line before it in the talk is sent as context, but never the one after it: with that the model leaves out the end of the last word.

What was tried, with what it brought:

- **A low stability** (0.3 of 1) lets the voice move. At 0.0 it moves more, but says other words in one line of five.
- **A voice plays what its description lets it.** The first ten voices were described as calm and even, and stayed so whatever the direction. Now every description names the temper, the laugh and the anger, and says that this is an actor and not a narrator.
- **Directions where the feeling changes**, not only at the start: the movement of the voice (the range of its pitch and half that of its strength) grew from 24.3 to 25.5 semitones in 16 lines.
- **Three takes, of which the liveliest is kept**: 27.6 in the same lines.
- **Laughter in steps over short clauses**, `starts laughing`, then `laughs harder`. A single `laughs` often gives only a smile in the voice.
- **No description of the voice before each line.** The former voices needed it to stay themselves, these do not: without it they moved more and had fewer faults.

A change of the text, the direction or the voice makes the recording out of date.

## The English voices

At the owner's wish of Dec 29, 2026 Yurchyk, Sych and the four residents have a Ukrainian accent in English: noticeable in every line, and every word easy to understand. The five others, who talk at length, have none. At first all eleven had it, and only the introduction and Myroslava's last monologue did not. The English text is `text_en`, or `spoken_en` where a line has it. The directions of `cast.py` hold for both languages.

**How the accent is made.** The model does not get English letters but the sounds of the words in the International Phonetic Alphabet, as a Ukrainian says them, and every direction begins with `strong Ukrainian accent`:

```
Because out in the light, everybody lies.
[strong Ukrainian accent, whispering, dead serious] bɪˈkɔz aʊt ɪn zɛ laɪt, [strong Ukrainian accent, giggles] ˈɛvribɔdi laɪz.
```

- `sounds_en.txt` holds the sounds of each word of these lines, with Ukrainian vowels, none of them swallowed, and with every r. The endings of "lamps" and "Ostap’s" follow by rule. If a text has a word that is not there, `--check` names it, and nothing is recorded or paid for until it has a row. Numbers are written in words. The names have rows of their own (`sych`, `sɪtʃ`), so that nothing in `spoken_en` needs to be spelled for the voice. The stress stands in this file too, and signs for it in the text are left out.
- `ACCENT` in `english.py` holds what becomes of the sounds that Ukrainian does not have: th becomes z or t, w becomes v, the a of "map" an e, ng gets its g, and h has a voice. **With fewer rows the accent is weaker.** A change makes the recordings out of date that hold one of the sounds.
- `SOUNDS` in `english.py` is for a word that sounds different in one line, such as "wind" for what one does with a clock. At present it holds words that the accent made too much like others, "feet" like "fit": in these lines they are said more as in English.
- A starred word goes in capitals of the phonetic letters. In a trial with two takes that made it the strongest, a longer vowel did not.
- What the accent makes too much like another word the listener writes down as that word: "walk" as "work", "Ford" at the end as "fort". Often another wording helps more than another sound.

**Who has no accent.** `WITHOUT_ACCENT` in `english.py` names the speakers with the long conversations: Myroslava, Hnat, Ostap, Teofila and the guard. It holds for all their lines, also for the shouts and for what Myroslava says to herself, so that nobody has an accent in one line and none in the next. Their lines are sent in English letters, and no direction says a word about an accent. Only the names in them, and "Shluza" and "yoi", have their sounds, because nobody can read "Hnat" or "Mlyny" from English letters. In a trial of 36 takes of six lines the r fell by 4.8 dB on average when nothing was said about an accent, by 5.1 dB with `native English speaker` and by 6.6 dB with `no accent` in the direction. Such a take is made again if its r falls by 8 dB or more, unless the line has a Ukrainian word with an r, and the one that rolls it least is preferred.

**What is required of a take**, besides what holds for Ukrainian:

- The words are compared by their sound, because the listener writes "Your chicks" for "Yurchyk’s" and "63" for "sixty-three". For the names and the cries `SPELLED` says how they may be written. Any other word that differs is a fault.
- It may be longer than the Ukrainian recording by 38 % or by 0.95 s, whichever is more, because the scenes were cut to that one. The twelve whispers together may be 3 % longer. After a take that is too long the voice is asked to speak fast, and if all are, the shortest is kept and the line is named.
- From 7.8 to 17.5 letters a second, from 4 if the line is short. English had 1.2 times as many as Ukrainian in the trial.
- The r has to be rolled: at it the strength between 400 and 4000 Hz falls for some hundredths of a second while the voice goes on. A take with two or more r and a mean of less than 5 dB is made again, and of the takes without a fault the one is kept that is lively and rolls its r most.

**The trial** of Dec 29, 2026: 12 lines, all eleven voices, one or two takes each. The Ukrainian recordings of the same voices are the measure.

| Way | Fall at the r before a vowel | Share of r over 5 dB | Hiss at a voiced th | Hiss at a w |
| --- | --- | --- | --- | --- |
| Ukrainian recordings (р, з, в) | 13.1 dB | 0.96 | -15.1 dB | -15.8 dB |
| English text, nothing said about an accent | 4.7 | 0.38 | -20.9 | -19.7 |
| English text, `[strong Ukrainian accent]` before it | 5.2 | 0.50 | -21.2 | -20.4 |
| English words in Ukrainian letters, `uk` as the language | 6.4 | 0.50 | -21.5 | -20.9 |
| Phonetic letters with fewer sounds of `ACCENT` | 9.4 | 0.69 | -21.1 | -14.8 |
| **Phonetic letters and the accent in every direction** | **11.1** | **0.88** | **-13.5** | **-16.0** |

Without phonetic letters the voices speak English nearly without an accent, although they were designed from Ukrainian speech. A direction alone, a long description of the accent, another language code, a Ukrainian line before it, a higher similarity and respelled words ("Zis is") changed little. The listener understood nearly every word of the chosen way.

**How far this can be trusted.** The numbers show that the sounds were made as in Ukrainian. They do not show how an accent sounds to a person, whether it seems natural, or whether it is too strong. The measure of the r is unreliable in shouts, in whispers and for Teofila. The sounds of vowels and the melody were measured too, but these measures did not tell the ways apart. Nobody had listened when this was written.

## Calm lines

The way above looks for movement. The introduction is the opposite, at the owner's wish of Dec 27, 2026: Myroslava thinks aloud, sad and quiet, without jokes, sighs or whispers. `CALM` in `cast.py` holds the beginnings of the ids of such lines, at present `myroslava_intro_`. For them:

- All have the same direction, and `TURNS` has nothing for them: one mood from the first line to the last.
- The stability is 0.8 instead of 0.3 (`CALM_SETTINGS` in `eleven.py`). In a trial with this direction and 12 takes 0.5, 0.8 and 1.0 differed little; 0.3 was not tried with it.
- A line that nothing comes before gets a calm one of the same speaker as context, so that no other mood is sent with it.
- There are at least four takes. Of those without a fault the one is kept that moves least and whose pace is nearest to 8.5 letters a second, so that all lines go on at about the same pace.
- A quiet voice creaks at the end of a sentence, and the measure reads a creak as a note an octave too low. In calm lines these notes are put back before the movement is measured. The column `liveliness` in `recordings_check.tsv` holds that value.

In the introduction the movement fell from 21.4 to 13.7 on average, both measured without creaks, and the range of the notes from 12.0 to 5.7 semitones. The middle note of the lines lies between 148 and 178 Hz, where it was 160 to 235 Hz before. Whether it sounds sad is for a listener to say.

The lines 11 and 12 of the introduction are the halves of one take: a subtitle holds at most 90 characters, and the whole text had more. The take was cut in the middle of the pause of 0.9 s between two sentences, and each half was finished, heard and noted like a take of its own. In `built.json` they have `cut_from`, the text that was spoken in one go. If one of them changes or is named in a call, it is recorded alone.

Only the calm lines have these settings in what makes a recording out of date. If a line becomes calm or stops being so, it alone is recorded again.

## How a recording is made

1. `eleven_v4` speaks the line with 48 kHz, three times, a calm one four times.
2. The silence at the ends is cut to 0.06 and 0.09 s, what lies below 50 Hz is taken away, and the loudness is set: -18 dB in the parts with a voice, 2 dB more for a shout, 2.5 dB less for a whisper (`LEVELS` in `cast.py`).
3. `scribe_v3` writes down what it hears. The Ukrainian words are compared without case, punctuation, stress and spaces. The old spelling «сьлюза» on the sluice counts as «слюза», which sounds the same.
4. The length, the pauses, the noise, cut ends, the level and the movement of the voice are measured.
5. While all takes have other words or something out of its limits, there is another one, up to eight in all. Of those without a fault the liveliest is kept, or the calmest of a calm line, and its row in `recordings_check.tsv` says what is still wrong.

The comparison finds missing, added and misread words. It does not hear a wrong stress or whether a line is well played. For that someone has to listen.

## The Ukrainian language

Every description in `cast.py` begins with the same sentence: a native Ukrainian speaker, born and raised in Ukraine, who speaks only Ukrainian, in clear standard pronunciation, without a foreign, English or Russian accent. No description and no direction in `cast.py` names an accent, and every request for a Ukrainian line states `"language_code": "uk"`. Only `english.py` adds an accent, and only to English lines, which are sent with `"en"`.

**The measurements below were made with the ten voices of Dec 26 that came before the present ones, and have not been repeated.** The present descriptions begin with the same sentence, and come from the same model.

`scribe_v3`, left to find the language itself, heard Ukrainian in all ten voices, with a probability of 0.965 to 0.989. That says little about an accent: it judges the words. Twelve proposals that were designed with a strong Russian or English accent, only to try the measure, and never saved as voices, came out the same. So the sounds were measured too, with a phone recogniser (`wav2vec2-lv-60-espeak-cv-ft`, not part of this repository), in all recordings at the times of the letters:

| Heard as in Russian | Voices of Dec 25, "slight western Ukrainian accent" | First voices of Dec 26 |
| --- | --- | --- |
| г as [ɡ] | 1 of 121 | 0 of 122 |
| ч soft | 38 of 106 | 2 of 103 |
| щ without its second half | 18 of 46 | 7 of 46 |
| в at the end of a syllable as [f] | 13 of 90 | 9 of 89 |
| unstressed о as а | 38 of 169 | 9 of 142 |

For every speaker the best proposal of `eleven_ttv_v4` was better in this than the best of `eleven_ttv_v3`, so all voices come from the former. The recogniser makes mistakes of its own, and nobody has listened yet.

## The voices

Designed on Dec 26, 2026, all with `eleven_ttv_v4`, from six proposals for each speaker, and 18 for Myroslava. Those were chosen that move most, say every word and differ most from all others. They are in the account under "Poltva 2" and the speaker (Sych is "Poltva sych", Myroslava "Poltva 2 myroslava young"). The names without the 2, and "Poltva 2 myroslava", are earlier voices that the game no longer uses. The full descriptions, the seed and the number of the chosen proposal (from 0) are in `cast.py`; the same description gives a similar voice and not the same one, so the ids matter.

| Speaker | Who | Voice id | Seed, proposal |
| --- | --- | --- | --- |
| `myroslava` | Myroslava, the heroine | `9Ft5rZu2C7Tzprmzht0y` | 306, 1 |
| `teofila` | Teofila, the old bell-ringer | `RvLxBL7eVk2KPWXxOvqf` | 201, 0 |
| `hnat` | Hnat, head of the Masons | `GQCUqkeiEXuFM7M4PVPG` | 202, 1 |
| `yurchyk` | Yurchyk, who sells maps | `8hvFxiYHdEsTIhgxWGmO` | 201, 2 |
| `ostap` | Ostap, the sluice keeper | `mqXcVZmM1NHuFPLoJV3E` | 201, 0 |
| `sych` | Sych, who sells the first map in a dark corner | `RhZWwnd1o7PKFUAqBsvS` | 103, 0 |
| `guard` | The guard of the footbridge | `nyb2xZcvWCCOFjNHiBr2` | 202, 0 |
| `resident_1` | A woman in her forties, rumours | `6mybGbxlH89slApfQsIj` | 201, 1 |
| `resident_2` | A man in his thirties, rumours and the seller of the rags | `37SJo43r5gSq3cTmvfRu` | 201, 1 |
| `resident_3` | An old man, rumours | `Kv3EjVoivQAuIEAV22Ww` | 202, 2 |
| `resident_4` | A young woman, rumours | `80vybZXZo9MhKIL9qyDi` | 202, 1 |

Yurchyk is a boy of about 12 in the story. ElevenLabs refuses to design the voice of a child, and the refusal was not worked around: his voice is that of a very young man. A real child's voice needs a recording of a person, see below.

## Licence

The recordings were made with a paid plan of ElevenLabs. Its [terms](https://elevenlabs.io/terms-of-use) allow commercial use for paying users (section 1c) and leave the rights in what was made to the user (section 4c), within the [policy on prohibited use](https://elevenlabs.io/use-policy). Recording again needs a paid plan too.

## Recordings of people

Copy the file (OGG Vorbis, mono, 48 kHz) over the one in `audio/voice/` and run `tools/make_voices.sh --by-hand <id>`, or over the one in `audio/voice/en/` and add `--english`. From then on it counts as final and is never replaced, unless its line is named in a call. If the text of the line changes, the test and `--check` say so.

## Drafts

`--draft` computes a recording from the text with a synthesizer written for this project, for lines that have no recording of their present text. It refuses the others. It asks nobody and costs nothing, and the words are right, but it sounds like a machine. It is there for new lines: with a draft the length of a scene can be tried before the line is recorded. A draft fails `tests/test_lines.gd` until it is replaced. The synthesizer speaks only Ukrainian.
