# Music

The music of the game is made with [ElevenLabs Music](https://elevenlabs.io/docs/overview/capabilities/music) from the words in `pieces.py` and finished by the scripts in this folder. The files are in `audio/music/`, and `autoload/music_player.gd` plays them.

```
tools/make_music.sh --ask <folder> <piece> ... [--seed <number>] [--again]   # new takes
tools/make_music.sh --finish <folder> [<piece> ...]                # the pieces of the game from takes
tools/make_music.sh --check [<piece> ...]                          # measures the pieces of the game
```

`--ask` needs a paid plan of ElevenLabs. The key comes from the variable `ELEVENLABS_API_KEY`, or from a file whose path is in `ELEVENLABS_KEY_FILE`. That file holds nothing but the key, or a line `elevenlabs_api_key: ...`. A take costs as many seconds of the plan as it is long. A take that is in the folder already is only replaced with `--again`. Takes are WAV files of up to 30 MB and do not belong in the repository.

| File | Holds |
| --- | --- |
| `pieces.py` | The words, the seed and the date of every piece |
| `ask.py` | Asks for takes |
| `finish.py` | Trims a take, evens it out, joins the end of a loop to an earlier moment, sets the loudness, writes OGG Vorbis and `audio/music/pieces.tres` |
| `measure.py` | Loudness, peaks, notes and key |
| `check.py` | Measures the finished files and fails if one is too loud, too quiet, cut off or has a hole |

## What it should sound like

An inhabited storm drain at night: dark, sparse, slow and humane. People live here, so the station is warm, and everything outside it is not. The music accompanies. The bell, the water, voices and the feelers come first, and the music steps back for them.

- **Instruments.** A hammered dulcimer, the tsymbaly of Galicia, for the people. Bass clarinet and duduk for single persons. Felt piano and plucked cello for what is dry and bare. Violas, cellos and basses below all of it. A wordless low choir only in the surge.
- **Key.** Everything rests on D, because the bell does: its strike note is a D, with F and A among its partials (`tools/sounds/places.py`). The station has D minor and D dorian. Under the station the ground sinks: the first piece of the drought has the notes of D dorian over an E, and the second one, the passage and the sluice have the notes of D phrygian over a G. After the choice it is D minor again.
- **Tempo.** 60 beats a minute or no beat at all. The surge alone has a pulse, twice as fast.
- **No** drum kit, no sung or spoken words except in the song «Тихо, Полтво», and no bells, water, steps or creaking: these are sounds of the game, and a player must be able to trust them.
- **Motifs.** Myroslava's is D, F, E, A, slowly, on the tsymbaly. That of the bell is the falling fifth from A to D. The words of the pieces ask for them, but the service does not follow single notes reliably.

## Where each piece plays

| Piece | Where | What it is |
| --- | --- | --- |
| `song` | Main menu and credits, first | The ballad «Тихо, Полтво», sung by Myroslava, from Suno: see [title_song.md](title_song.md) |
| `menu` | Main menu, after the song | Tsymbaly alone over soft strings, then the bass clarinet |
| `intro` | Introduction of a new game, under Myroslava's voice | A piano chord every six seconds, ends on D |
| `tunnel` | Zone 1 | A held D and A, later a far duduk |
| `station_1`, `_2`, `_3` | Zones 2, 3 and 4 at the working level, in turn | A tune on the tsymbaly; piano chords; a lullaby |
| `drought_1`, `_2` | The same zones in the drought, in turn | Dry piano notes and a thin violin; plucked notes and a duduk |
| `passage` | Zone 5 | Low held strings that swell and sink |
| `sluice` | Zones 6 and 7 | Piano and bass clarinet, waiting |
| `surge` | The surge, wherever she is | A restless figure of the strings, the choir swells above it. It has no end |
| `silence` | The hall after the choice, and the final shots, whichever way she has chosen | A lone viola, then a piano |
| `credits` | Credits, after the song | Broken chords on the tsymbaly |

## Takes

Made on December 25, 2026 with the model `music_v2_5`, as composition plans, in WAV at 48 kHz. The words are in `pieces.py`. The same words and seed give a similar take, not the same one, so the files in `audio/music/` cannot be made again bit by bit. After changes in `finish.py` alone the takes are needed, or new ones.

| Piece | Seed | Length asked for |
| --- | --- | --- |
| `menu` | 61259883 | 125 s |
| `intro` | 909114146 | 85 s |
| `tunnel` | 2104218457 | 120 s |
| `station_1` | 1437113882 | 140 s |
| `station_2` | 1198252520 | 135 s |
| `station_3` | 678892739 | 130 s |
| `drought_1` | 1761771149 | 145 s |
| `drought_2` | 311697229 | 120 s |
| `passage` | 1187268136 | 145 s |
| `sluice` | 305454892 | 140 s |
| `surge` | 408811729 | 150 s |
| `silence` | 1506169842 | 145 s |
| `credits` | 1670689994 | 140 s |

In all 45 minutes and 15 seconds were generated for them, with seven takes that are not used: four that hardly left their first note, one with a steady beat, one in another key, and one that is finished but fits no scene any more. That is a chorale in D major for the end after the bell, which was a hopeful one until December 28, 2026 (seed 1243749092). It lies as `truth.ogg` in this folder in the working copy of the owner.

## Finishing

Every piece has -23 LUFS and peaks of at most about -4 dB. The differences between loud and quiet parts are made 40 % smaller, because a quiet end would drown in the water and a loud one would cover a voice. What lies below 38 Hz is taken away.

A piece begins and ends softly, and the game leaves a pause between two pieces. Only `surge` goes on for as long as the water is high: `finish.py` looks for two moments that sound most alike, blends the later one into the earlier one over four seconds, and the game jumps back there.

### The song

The owner's file from Suno stays in this folder and is not in the repository. It is turned into a take first:

```
ffmpeg -i "tools/music/Тихо, Полтво.mp3" -map 0:a -ar 48000 -ac 2 <folder>/song.wav
tools/make_music.sh --finish <folder> song
```

It is mixed already, so its loud and quiet parts stay as they are, and only the loudness of the whole is set.

## Licence

The music was made with ElevenLabs Music on a paid plan. The [music terms](https://elevenlabs.io/music-terms), as of October 9, 2026, allow its use in a game without naming the source, as long as the game counts as an indie game there: less than $500,000 of revenue with this game, and less than $1,000,000 a year with all games of its publisher. The plan does not cover film, television, radio and games above these limits.

The files are a part of this game. The terms forbid offering the output to others as a collection of music (section 4.2), so nobody may take the files from here for other works. See the note in [audio/music](../../audio/music/README.md).
