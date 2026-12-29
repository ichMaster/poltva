# Phase 6 decisions: English adaptation

Base commit: `b2d72f9`. Started: Dec 29, 2026, 04:55.

To change a decision, name its number and say what you want instead.

| No. | Decision | Cost to change | Status |
| --- | --- | --- | --- |
| D1 | All texts of the screen stand in two translation files, `texts/uk.po` and `texts/en.po`, under the same keys | Medium | Confirmed |
| D2 | The game starts in Ukrainian on every computer, whatever the system speaks, until the player chooses English | Low | Changed on Dec 29, 2026 |
| D3 | The language is changed with one press in the main menu, and in the settings on the page of the subtitles. One setting for texts and voices together | Low | Confirmed |
| D4 | «Українська» stands in Ukrainian on the English screen, as the name of the language in the menus | Low | Confirmed |
| D5 | «Reset all» in the settings keeps the language | Low | Confirmed |
| D6 | Names of people, and Stari Mlyny, are written in Latin letters and not translated. Dry Ford is translated, as in the documents | Medium | Confirmed |
| D7 | English texts use British spelling | Medium | Confirmed |
| D8 | The two rusty Polish plates that point to the wheel get a translation on the English screen too, «ŚLUZA 1889» does not: Myroslava reads it aloud and guesses | Low | Confirmed |
| D9 | `--english` starts the game in English without changing the settings | Low | Confirmed |
| D10 | The copyright line of the app holds both languages: "© 2026. Усі права захищено. All rights reserved." It replaces D29 of Phase 5 | Low | Confirmed |
| D11 | Teofila mishears English words in English: "ringing / Bringing?", "right / Tight?", "abandoned / A bandage?". The jokes are new, what she says beside them stays | Medium | Confirmed |
| D12 | The loading screen of a new game stands at least 5 seconds in English, so that the text about the accent can be read. In Ukrainian and for a saved game nothing waits | Low | Confirmed |
| D13 | The word «Завантаження…» on the loading screen no longer loses its last two letters while its dots move. This is a small change of the Ukrainian version | Low | Confirmed |
| D14 | The accent is made with phonetic letters: "th" is said as "z" or "t", "w" as "v", and every "r" is rolled. Only Yurchyk, Sych and the four residents have it. Myroslava, Hnat, Ostap, Teofila and the guard get English letters and have none | Medium: some thousand credits for each speaker, most for Myroslava | Changed on Dec 29, 2026 |
| D15 | An English recording may be at most 40 % longer than the Ukrainian one, because the scenes stay as they were cut | Medium | Confirmed |
| D16 | Ten signs have a translation. It appears only while she is near, looks at the sign and lamp light falls on it | Low | Confirmed |
| D17 | On the English maps some places have shorter or other words: BRIDGE, WATER WHEEL, HNAT, THE HEAD, NO WAY THROUGH | Low | Confirmed |
| D18 | A line that sounds while the language changes is said to its end as it began. An open question is asked again in the new language | Low | Confirmed |
| D19 | An English subtitle has rows of up to 55 letters instead of 51 | Low | Confirmed |

## Working time

By the clock, from the owner's message until everything stopped.

| Start | End | Time | What |
| --- | --- | --- | --- |
| Dec 29, 2026, 04:55 | Dec 29, 2026, 08:40 | 3 h 45 min | The phase, up to its commit |
| Dec 29, 2026, 15:24 | Dec 29, 2026, 15:59 | 35 min | Five speakers without an accent |
| Dec 29, 2026, 17:18 | Dec 29, 2026, 17:41 | 23 min | Ukrainian at the first start, new installers, the end of the phase |

## Answers before the start

1. **Are the English voices recorded, and do they have an accent?** On Dec 29, 2026, before the questions were asked: «в голосах зроби укр акцент». So all lines are recorded in English, and everybody speaks it with a Ukrainian accent.
2. **How strong is the accent?** «Помітний, але зрозумілий»: the same voices as now, the accent is heard in every line, and the words are easy to understand without subtitles.
3. **Do the signs in the station stay Ukrainian?** Yes, and the screen tells the English meaning of an important sign when the player comes near it. Names on the walls have no translation.
4. **Does the owner see the English lines before they are recorded?** No: «записуй одразу». All texts stand beside the Ukrainian ones in a file, and lines that the owner changes are recorded again one by one.
5. **The song «Тихо, Полтво»** stays Ukrainian, without a translation anywhere.
6. **What is not translated** was told to the owner before the questions, and they raised no objection: signs and inscriptions of the station, the two Polish inscriptions, the song, the sounds of the crowd (they hold no words), names of people and of Stari Mlyny (written in Latin letters), the help texts of `--debug-keys` and `--probe`, and the teaser, which has English titles already.
7. **A message about the accent**, asked while the work was going on (Dec 29, 2026): «в англ версії треба додати меседж що голоса згенерені з укр акцентом спеціально». The English version says so on the loading screen of a new game, before the first voice, and in the credits. The README and the page of the release say it too. The Ukrainian version has no such text. The places and the words were proposed by Claude, and the owner agreed («не заперечую»): "Everyone here speaks English with a Ukrainian accent. This is intentional: the story takes place in Lviv."

With these answers the owner approved what the Roadmap proposed for this phase.

## The owner's wishes while the work went on

All three came on Dec 29, 2026, when all English lines had been recorded once.

8. **The monologues have no accent.** «інтро монолог і в кінці монолог Мирослави перепиши правильною англ і без акценту». The eleven lines of the introduction and the fourteen that Myroslava says at the end of both stories were written anew in correct English and recorded with her voice without an accent. In the station she keeps it like everybody else.
9. **English as native speakers use it.** «також пройдись по всім діалогам і переконайся що це не дослівний переклад а нормальна англійска якщою говорять носії». All 358 lines were read again beside the Ukrainian ones, once by Claude and once by an agent that knew nothing of the first reading, and about 300 of them have new words.
10. **Living speech.** «також додай розмовні слова щоб мова була жива». The new words are those people say aloud: contractions, half sentences, "nah", "yeah", "hang on", "suit yourself", "ask me another". What still counts is that everybody keeps a manner of speech of their own, and that no word belongs to one English place only.

The lines with new words were recorded again. The text about the accent (7) stays as the owner approved it, although the introduction that follows it has none.

## The owner's changes after the phase

11. **Those who talk at length have no accent** (Dec 29, 2026): «не має бути акцентів у Мирослави, Гната, Остапа і Теофіли, там де довгі розмови. може ще хтось?», and a little later «ще охоронця на вході». See [D14](#d14-how-the-accent-is-made). This replaces the answers 1 and 2 for these five, and what the wish 8 says about Myroslava in the station.
12. **Ukrainian is the language of the first start** (Dec 29, 2026): «по замовченю зроби укр версію і заапдейть істалятори». See [D2](#d2-the-language-at-the-first-start). This replaces what the Roadmap said about the language of the system.
13. **The end of the phase** (Dec 29, 2026): «все що зроблено - добре», and after Claude had written that the commits and release 1.1.0 wait for the approval of the whole phase: «пушай». So all decisions are confirmed, and Yurchyk keeps his accent. The owner did not say whether they had listened to all English recordings, and nobody without Ukrainian has played the level (6.7 and 6.8, see [Accepted without a check](../../specification/Roadmap.md#accepted-without-a-check)).
14. **No page says any more that the English version is still to come** (Dec 29, 2026): «в рідмі забери меседж що англ версіх ще нема», «в обох». The README and the page of release 1.1.0 say how to switch to English, and the page of release 1.0.0 leads to 1.1.0.

## Decisions

### D1. Two translation files with keys

- **Chosen:** `texts/uk.po` and `texts/en.po` in the gettext format, which the engine reads itself. Scenes and scripts hold keys such as `MENU_CONTINUE`.
- **Why:** One file for each language, as the Roadmap says; plural forms ("1 сірник, 2 сірники, 5 сірників") are built in, and a translator can open the files in any program for this format.
- **Alternatives:** The Ukrainian text itself as the key: less to change now, but every correction of a Ukrainian text would lose its translation. A table (CSV): no comments and no plural forms.
- **Cost to change:** Medium.
- **Where:** `texts/`, `project.godot`; Architecture.md.
- **Departs from the documents:** No.

### D2. The language at the first start

- **Status:** Changed on Dec 29, 2026, by the owner's wish 12.
- **Chosen:** The game speaks Ukrainian until the player chooses English, in the main menu or in the settings. The language of the system does not count. The file of the settings is written only when something has been changed, as in version 1.0.0, and one that names no language means Ukrainian.
- **Before:** Without a file of settings the language of the system counted: Ukrainian if that was Ukrainian, otherwise English. Whoever had settings or a saved game from version 1.0.0 stayed with Ukrainian, and the first start wrote the file.
- **What does not change:** The installer for Windows still speaks the language of Windows, and English where that is neither of the two. It has no button for another language, and whoever cannot read it cannot install the game.
- **Why:** The owner's wish. Whoever wants English finds the button «English» in the main menu; the README and the page of the release name it.
- **Alternatives:** The language of the system as before, or a question at the first start.
- **Cost to change:** Low.
- **Where:** `autoload/settings.gd`.
- **Departs from the documents:** Yes, from the first text of Phase 6 in the Roadmap, which has been changed.

### D3. Where the language is chosen

- **Chosen:** A button in the main menu that shows the name of the other language, and the first row on the page "Subtitles" of the settings, which also open during the game. Texts and voices change together.
- **Alternatives:** Voices and texts apart, for example Ukrainian voices with English subtitles. It would be one more setting; the data allow it.
- **Cost to change:** Low.
- **Where:** `menu/`; UX.md.
- **Departs from the documents:** No.

### D4. The name of a language in itself

- **Chosen:** Each language is called in its own words, also while the game speaks the other one.
- **Why:** Whoever has got the wrong language by accident finds the way back.
- **Alternatives:** "Ukrainian" in the English version.
- **Cost to change:** Low.
- **Where:** `menu/`.
- **Departs from the documents:** Criterion 6.2 allows Ukrainian text only on the signs of the station. This word is the one exception.

### D5. Resetting keeps the language

- **Chosen:** "Reset all" gives back all values and keys, but the language stays.
- **Why:** Otherwise the menu would answer an English player in Ukrainian.
- **Cost to change:** Low.
- **Where:** `autoload/settings.gd`.
- **Departs from the documents:** No.

### D6. Names

- **Chosen:** Myroslava, Teofila, Hnat Tseholka, Yurchyk, Ostap, Sych, Stari Mlyny, Lviv, Poltva; but Dry Ford, the Masons, the abandoned tunnels.
- **Why:** So the English documents say it since Phase 0. The voices pronounce the names as in Ukrainian.
- **Alternatives:** "Old Mills" for Stari Mlyny, "Owl" for Sych.
- **Cost to change:** Medium: the lines with the name are recorded again.
- **Where:** [glossary.md](glossary.md), `data/lines.json`, `texts/en.po`.
- **Departs from the documents:** No.

### D7. British spelling

- **Chosen:** "grey", "metre", "licence", as in the documents.
- **Cost to change:** Medium for the texts, nothing for the voices.
- **Departs from the documents:** No.

### D8. What is translated on the signs

- **Chosen:** «СЬОГОДНІ», «НАЙВИЩА ВОДА», the marks of the way to Dry Ford, and the plates «DO ZAWORU ŚLUZY». Not the names on the walls, the dates, «ДЗВІН» and «МАПИ», whose prompts say it, and «ŚLUZA 1889».
- **Why:** A Ukrainian understands the plates half by herself; an English player would not, and they point to the wheel. The inscription on the sluice is a scene of its own, in which Myroslava guesses.
- **Cost to change:** Low.
- **Where:** `level/signs/`, `texts/en.po`; UX.md.
- **Departs from the documents:** Yes, twice. The Roadmap counted «ŚLUZA 1889» among the signs with a translation. The owner had been told that neither of the two Polish inscriptions would be translated, and the plates now have a text on the screen; the paint on them stays Polish.

### D9. An argument for English

- **Chosen:** `godot --path . -- --game --english` begins a game in English, and so do the tools for pictures and measurements. Without `--game` it opens the main menu in English. The language in the settings stays as it was, unless the player chooses one.
- **Cost to change:** Low.
- **Where:** `level/start.gd`; CLAUDE.md.
- **Departs from the documents:** No.

### D10. The copyright line of the app

- **Chosen:** "© 2026. Усі права захищено. All rights reserved.", which macOS shows under "Get Info". It replaces D29 of Phase 5, which had the Ukrainian sentence only.
- **Why:** The file has one line for all languages of the system.
- **Cost to change:** Low.
- **Where:** `export_presets.cfg`.
- **Departs from the documents:** No.

### D11. New jokes where Teofila hears wrong

- **Chosen:** Teofila hears half and answers something else, which is a play on Ukrainian words. In English she mishears English words: "ringing / Bringing?", "right / Tight?", "abandoned / A bandage?".
- **Why:** A translation word by word would leave answers without any reason.
- **Alternatives:** To let her miss words without a joke.
- **Cost to change:** Medium: some lines are recorded again.
- **Where:** `data/lines.json`, the lines `teofila_…`.
- **Departs from the documents:** No. Criterion 6.7 asks for the meaning, the facts and the character, not for the same words.

### D12. Time to read about the accent

- **Chosen:** The loading screen of a new English game gives way to the game after 5 seconds at the earliest (`reading_s` of `LoadingCurtain`).
- **Why:** The text has 17 words (18 since the change of D14), and a later start takes only 2 to 3 seconds.
- **Alternatives:** To keep the text over the first dark seconds of the introduction, or to accept that some do not finish it.
- **Cost to change:** Low.
- **Where:** `menu/loading_curtain.gd`, `menu/loading.gd`.
- **Departs from the documents:** No.

### D13. The word on the loading screen

- **Chosen:** The word stands whole, and only three dots after it come and go. In 1.0.0 the last two letters went with the dots, because "…" is one sign and was counted as three.
- **Cost to change:** Low.
- **Where:** `menu/loading_curtain.gd`.
- **Departs from the documents:** The Ukrainian version was meant to stay as it was. This is the correction of a fault in it.

### D14. How the accent is made

- **Chosen:** The voices do not get English letters but the sounds of the words in phonetic letters, as a Ukrainian says them, and every direction begins with "strong Ukrainian accent". `sounds_en.txt` holds the sounds of every word.
- **Why:** The owner asked for an accent that is heard in every line and leaves the words easy to understand. Asked for with words alone, the voices spoke nearly like somebody born to English. In a trial with twelve lines and all eleven voices the chosen way came closest to how the same voices sound in Ukrainian: 88 % of the "r" were rolled, 96 % in their Ukrainian recordings, and 50 % or less with English letters. A program that writes down what it hears has to understand every word, or the line is made again.
- **Changed on Dec 29, 2026.** At first everybody had the accent except Myroslava in her monologues. Now Myroslava, Hnat, Ostap, Teofila and the guard have none, at the owner's wish (11). It was taken to hold for all their lines and not only for those in the long conversations: a person who has an accent in a shout and none in the talk after it would sound like two people. So 252 lines were recorded again for about 47,000 credits, second attempts included, and the 25 of the monologues stayed as they were.
- **Yurchyk keeps his accent**, because the owner did not name him, although his conversations are as long as those of Hnat and Teofila (61 of his words in the longest, 56 and 62 in theirs).
- **What follows from it.** The text about the accent (7) said "Everyone here", which was no longer true. It now says "Some people here speak English with a Ukrainian accent", and the credits and the README speak of some of the voices. D12 stays: the text is one word longer.
- **The monologues**, and since the change all lines of the five (`WITHOUT_ACCENT` in `english.py`), are sent in English letters, and nothing is said about an accent. In a trial with 36 takes of six lines that gave the least of it: to ask for a "native English speaker" did not help, and to forbid the accent brought some of it back. Only names and the words "Shluza" and "yoi" keep their phonetic letters.
- **Alternatives:** The same with a weaker accent (69 % of the "r" rolled), or English letters with the accent only named.
- **Cost to change:** Medium. A speaker more or less in `WITHOUT_ACCENT` means that all lines of this speaker are recorded again. Fewer rows of `ACCENT` in `tools/voices/english.py` make the accent weaker, and then nearly all lines with an accent are recorded again.
- **Where:** `tools/voices/english.py`, `sounds_en.txt`; [README of the voices](../../tools/voices/README.md#the-english-voices).
- **Departs from the documents:** No.

### D15. Lengths

- **Chosen:** A recording may be 40 % longer than the Ukrainian one, or 1 second if the line is short, and the twelve whispers about the drought together 5 %. The introduction, the final shots and all conversations wait for the voices; the 54 seconds of the choice do not change.
- **Why:** So nothing in the level had to be cut anew, and the Ukrainian version stays as it is.
- **Cost to change:** Medium.
- **Where:** `tests/test_lines.gd`, `tools/voices/record.py`.
- **Departs from the documents:** No.

### D16. When a sign is translated

- **Chosen:** Ten places with six texts, among them the half-covered «СУХИЙ БРІД» over the bricked-up exit and the plate in the room of the tank. The text stands on a dark plate above the middle of the view, while she is near, in front of the sign and looks at it, nothing stands between, and enough light of a lamp falls on it.
- **Why:** Whoever cannot see the sign should not be told about it: on the way back it would show the way in the dark.
- **Alternatives:** The text at the sign itself, or a longer distance.
- **Cost to change:** Low. The distances and the light are in `data/balance.tres`.
- **Where:** `level/signs/`; UX.md.
- **Departs from the documents:** No.

### D17. Words on the English maps

- **Chosen:** BRIDGE, because FOOTBRIDGE ran through the wall of the hall; WATER WHEEL, because "the wheel" is the valve wheel in what people say; HNAT, THE HEAD; NO WAY THROUGH.
- **Cost to change:** Low.
- **Where:** `texts/en.po`, `player/player_map_places.gd`.
- **Departs from the documents:** No.

### D18. Changing the language in the middle of a talk

- **Chosen:** The line that sounds ends as it began, with its subtitle, and the next one is in the new language. Names, answers, prompts, captions, signs and an open map change at once.
- **Alternatives:** To break the line off and say it again.
- **Cost to change:** Low.
- **Where:** `autoload/voice_player.gd`.
- **Departs from the documents:** No.

### D19. Longer rows of English subtitles

- **Chosen:** 55 letters in a row.
- **Why:** English letters are narrower, so the row is no wider than the widest Ukrainian one. With 51 some lines would have come in two parts.
- **Cost to change:** Low.
- **Where:** `autoload/voice_player.gd`; Architecture.md.
- **Departs from the documents:** No.

## Code review

Level: high. Range: `b2d72f9` to the phase commit.

The `code-review` skill at level `high` went through the code. Three reviewing agents went through the rest at the same time: design, player experience and all English texts; architecture, rules and tools; tests against their criteria. Every finding was checked before it was acted on.

| Finding | Where | Outcome |
| --- | --- | --- |
| `--english` without `--game` got into the settings file with the next change of any setting | `autoload/settings.gd`, `level/start.gd` | Fixed, with tests |
| Somebody who has a saved game from version 1.0.0 but never changed a setting would have got English on an English system, because that version wrote no file then | `autoload/settings.gd` | Fixed (D2), with tests |
| A Ukrainian line that sounds while English is chosen was divided for the longer English rows | `autoload/voice_player.gd` | Fixed, with a test |
| The text of a sign could come and go in a flickering light and at the edge of the angle | `level/signs/sign_reader.gd` | Fixed, with tests |
| No English line could be recorded while the Ukrainian recording of any other line was missing | `tools/voices/record.py` | Fixed, with a test |
| A run for one line removed the recordings of lines that were no longer in `lines.json`, without saying so. Older than this phase | `tools/voices/record.py` | Fixed: only a run for all lines does it, afterwards, and names each; one made by hand stays; with tests |
| `--draft` with the name of a line replaced its recording. Older than this phase | `tools/voices/draft.py` | Fixed: it refuses, with a test |
| 19 of 358 English recordings were not heard word for word by the program; the test passed from 0.9 | `tools/voices/recordings_check_en.tsv`, `tests/test_lines.gd` | Fixed with the new texts: four are left, each with the same words and a letter heard differently. The test now demands full agreement of every line except these four and twelve Ukrainian ones, which it names |
| 11 English recordings hardly rolled the "r" | the same list | Six are left for a listener: words and vowels have the accent there too, and the measure is unsure for shouts and whispers |
| The table of what was heard could belong to another file than the one in the game | `tests/test_lines.gd`, `tools/voices/record.py` | Fixed: each row has the checksum of its file, and the test compares it |
| A change of the comparison left old numbers of agreement in the tables | `tools/voices/test_english.py` | Fixed: a test compares all 716 rows with what the comparison finds now |
| Texts could change places between two keys without a failing test for the Ukrainian version | `tests/test_first_release.gd` | Fixed: a test compares the order of the texts in every file with that of version 1.0.0. It was tried with two texts exchanged, and failed |
| The test for texts missing on the screens accepted a part of a text for the whole | `tests/test_english.gd` | Fixed: whole texts are compared, and those that stand within others are named |
| The search for words about an accent in the Ukrainian requests left parts of the file out | `tests/test_lines.gd` | Fixed: it goes through all of it |
| No test says that the English texts mean the same as the Ukrainian ones | `data/lines.json`, `texts/en.po` | Left: no test can. Two agents and Claude read both side by side, and the owner can in `lines.md` |
| The data of version 1.0.0 that the tests compare with was made in this phase | `tests/data/` | Left: the reviewer made it again from the tag `v1.0.0`, and it was the same |
| At 125 and 150 % a long subtitle covers a part of the list of keys | `autoload/voice_player.gd` | Left: the subtitle lies above the list on its own dark plate and is read whole, the list can be opened again, and smaller letters would go against what the player has chosen |
| `capture_texts.sh` leaves out screens that differ only in one short text | `tools/capture_texts.sh` | Run once with `--all`, see 6.4 in `validation.md` |
| Two things can only be tried by a person: the first start on Windows, and tools without Blender in the path | | Named in `validation.md` |
| The tables of signals and modules lacked the new listeners of `changed`, `intro_began`, `intro_ended` and `level_ended`; `spoken_en`, `tr_n()`, the order of `game.tscn` and the limit for whispers were described wrongly or not at all | `specification/Architecture.md` | Fixed |
| The Roadmap counted the inscription on the old sluice among the translated signs, and D8 did not say where it departs from what the owner was told | `specification/Roadmap.md`, D8 | Fixed |
| The entries of the pause menu had other names than in the English game | `specification/UX.md` | Fixed |
| "Ten voices" instead of eleven; two different times for `capture_texts.sh` | `CLAUDE.md`, `tools/capture_texts.sh` | Fixed; measured: 630 pictures in 46 s |
| The README gave the numbers of version 1.0.0 as those of the present game, and did not say that the list of the debug keys is in Ukrainian | `README.md` | Fixed |
| `test_player_settings` failed once in a full run: the movement of the camera between two pictures was compared with a limit for one tick, and on a busy Mac up to two ticks lie between them. Neither the camera nor this test had changed in the phase | `tests/test_player_settings.gd` | Fixed: the movement is divided by the time between the pictures, and the limit is the same. Old and new test find the same two faults that were put into the camera for a trial |
