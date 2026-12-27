"""The pieces of the game: what ElevenLabs Music is asked for, and what is done with the answer.
Only the song of the main menu comes from elsewhere: the owner has made it with Suno, see title_song.md.

The words of a piece are sent exactly as they stand here. A new take with the same words and the
same seed sounds alike, but is not the same recording. So the files in audio/music/ cannot be
made again bit by bit, and are kept in the repository.

They name no artist, no song and no real person: the terms of ElevenLabs forbid it.
"""

MODEL = "music_v2_5"


def chunk(name, seconds, cue, styles, without=(), adherence="high"):
    """A part of a piece. "adherence" is how closely it keeps to what came before it."""
    return {
        "name": name, "seconds": seconds, "cue": cue, "styles": styles, "without": list(without),
        "adherence": adherence,
    }


# What is said in every chunk of a piece, after its own words. The still pieces consist of hardly
# more than held notes, the others have a melody.
STILL = {
    "styles": [
        "instrumental chamber music", "dark ambient", "key of D minor", "60 BPM", "very slow",
        "sparse, long silences between notes", "quiet and restrained, no climax",
        "close microphones in a large brick vault, long natural reverb",
    ],
    "without": [
        "vocals", "singing", "lyrics", "speech", "whispering", "drum kit", "trailer percussion", "epic brass",
        "electronic beat", "synthesizer lead", "electric guitar", "church bells", "chimes", "gong",
        "water sounds", "dripping", "footsteps", "creaking", "vinyl noise", "sound effects",
    ],
}

CHAMBER = {
    "styles": [
        "instrumental chamber music", "acoustic instruments, played softly",
        "natural reverb of a large brick vault", "slow film score, restrained",
    ],
    "without": [
        "vocals", "singing", "lyrics", "speech", "whispering", "drum kit", "trailer percussion", "epic brass",
        "electronic beat", "synthesizer lead", "electric guitar", "church bells", "chimes", "gong",
        "water sounds", "footsteps", "sound effects",
    ],
}


# "seed" and "made" belong to the take that is in the game.
PIECES = {
    "menu": {
        "seed": 61259883,
        "made": "2026-12-25",
        "frame": CHAMBER,
        "chunks": [
            chunk(
                "Theme", 45, "the dulcimer begins at once with a slow lonely melody over soft strings", [
                    "solo hammered dulcimer (tsymbaly) with soft mallets, a slow lonely melody",
                    "melody grows from the four notes D F E A", "key of D minor, 60 BPM",
                    "chords D minor, B flat major, F major, A minor",
                    "cellos and violas hold soft chords in the middle register",
                    "trace of Galician folk music", "melancholic, humane",
                ]),
            chunk(
                "Answer", 45, "the bass clarinet takes over the melody, the dulcimer answers with single notes", [
                    "solo bass clarinet melody, warm and breathy",
                    "solo hammered dulcimer (tsymbaly) with soft mallets, sparse answers",
                    "key of D minor, 60 BPM", "chords G minor, D minor, B flat major, A minor",
                    "soft strings in the middle register", "tender",
                ], adherence="medium"),
            chunk(
                "Outro", 35, "the dulcimer plays the four notes D F E A once more, then the strings fade to silence", [
                    "solo hammered dulcimer (tsymbaly) with soft mallets, four slow notes D F E A",
                    "soft held string chord of D minor", "slow fade to silence",
                ], adherence="medium"),
        ],
    },
    # Under the voice that tells what this place is. It ends where the tunnel begins, on D and A.
    "intro": {
        "seed": 909114146,
        "made": "2026-12-25",
        "frame": CHAMBER,
        "chunks": [
            chunk(
                "Long ago", 45, "soft long string chords, a single piano note now and then, looking back at a lost time", [
                    "muted cellos and violas, soft long chords in the low and middle register",
                    "felt piano, single soft notes far apart", "key of D minor, 60 BPM",
                    "chords D minor, B flat major, G minor, D minor", "calm background without a melody",
                    "quiet, melancholic, humane",
                ], without=["solo melody", "swelling climax"]),
            chunk(
                "Down below", 40, "the chords sink to the open fifth D and A, stay there and fade to silence", [
                    "low cellos, one long open fifth D and A", "one last felt piano note D", "dark, wide, calm",
                    "slow fade to silence",
                ], without=["solo melody", "swelling climax"], adherence="medium"),
        ],
    },
    "tunnel": {
        "seed": 2104218457,
        "made": "2026-12-25",
        "frame": STILL,
        "chunks": [
            chunk(
                "Drone", 60, "one held note, nothing else", [
                    "solo double bass, one long bowed low D", "bowed metal overtones, very faint",
                    "drone, no melody, no rhythm", "darkness", "almost nothing happens", "vast empty space",
                ]),
            chunk(
                "Far light", 60, "the drone goes on, a duduk plays two long notes far away, then everything fades to silence", [
                    "double bass drone on D and A", "one distant duduk, two long low notes", "far away",
                    "slow fade to silence",
                ]),
        ],
    },
    "station_1": {
        "seed": 1437113882,
        "made": "2026-12-25",
        "frame": CHAMBER,
        "chunks": [
            chunk(
                "Theme", 50, "the dulcimer begins at once with a slow kind folk tune over warm strings", [
                    "solo hammered dulcimer (tsymbaly) with soft mallets, a slow simple folk tune",
                    "D dorian mode, 60 BPM", "chords D minor, G major, F major, D minor",
                    "muted cellos and violas, warm soft chords in the middle register",
                    "trace of Galician folk music", "homely, tired but kind",
                ]),
            chunk(
                "Second verse", 50, "a viola joins the tune, the dulcimer plays fewer notes", [
                    "solo viola plays the tune, muted and warm",
                    "solo hammered dulcimer (tsymbaly) with soft mallets, sparse accompaniment",
                    "D dorian mode, 60 BPM", "chords D minor, C major, G major, D minor",
                    "humane, calm evening",
                ], adherence="medium"),
            chunk(
                "Outro", 40, "single dulcimer notes, the strings settle on D and fade to silence", [
                    "solo hammered dulcimer (tsymbaly) with soft mallets, single notes far apart",
                    "muted strings settle on D minor", "slow fade to silence",
                ], adherence="medium"),
        ],
    },
    "station_2": {
        "seed": 1198252520,
        "made": "2026-12-25",
        "frame": STILL,
        "chunks": [
            chunk(
                "Intro", 30, "prepared piano, single low notes far apart", [
                    "felt piano with muted strings", "single low notes, far apart", "D dorian mode",
                    "soft viola harmonics", "intimate", "homely",
                ]),
            chunk(
                "Theme", 60, "bass clarinet and viola answer each other slowly", [
                    "bass clarinet and viola, slow dialogue of short phrases", "felt piano, single notes",
                    "D dorian mode", "warm", "humane", "like people talking quietly behind a curtain",
                ]),
            chunk(
                "Outro", 45, "only the piano is left, then silence", [
                    "felt piano, single notes far apart", "thinning out", "slow fade to silence",
                ]),
        ],
    },
    "station_3": {
        "seed": 678892739,
        "made": "2026-12-25",
        "frame": CHAMBER,
        "chunks": [
            chunk(
                "Lullaby", 50, "a duduk begins at once with a slow lullaby over soft cellos", [
                    "solo duduk, soft and low, a slow lullaby", "D dorian mode, 60 BPM",
                    "chords D minor, F major, G major, D minor",
                    "cellos and violas, very soft chords in the middle register", "night, people asleep",
                    "tender, humane",
                ]),
            chunk(
                "Second verse", 45, "the duduk rests, a cello hums the lullaby", [
                    "solo cello plays the lullaby, muted", "soft viola chords", "D dorian mode, 60 BPM",
                    "warm, sleepy",
                ], adherence="medium"),
            chunk(
                "Outro", 35, "the duduk plays one last long note, the strings fade to silence", [
                    "solo duduk, one last long low note D", "soft strings on D minor", "slow fade to silence",
                ], adherence="medium"),
        ],
    },
    "drought_1": {
        "seed": 1761771149,
        "made": "2026-12-25",
        "frame": CHAMBER,
        "chunks": [
            chunk(
                "Dry", 55, "a thin violin begins at once with a slow uneasy line, a few dry piano notes at irregular moments", [
                    "solo violin, thin harmonics without vibrato, a slow wandering line",
                    "prepared piano, a few dry muted notes at irregular moments",
                    "D phrygian mode with E flat, free time, no pulse", "exposed, uneasy, brittle",
                    "dry close sound",
                ], without=["steady beat", "repeated bass note", "drone"]),
            chunk(
                "Bare", 50, "the violin climbs and stops, a plucked cello answers", [
                    "solo violin, thin and high, short questioning phrases",
                    "cello pizzicato, irregular single notes", "prepared piano, dry muted notes",
                    "D phrygian mode, free time, no pulse", "waiting for something",
                ], without=["steady beat", "repeated bass note"], adherence="medium"),
            chunk(
                "Outro", 40, "one long violin harmonic is left and fades to silence", [
                    "one long violin harmonic on A", "a last dry piano note", "slow fade to silence",
                ], without=["steady beat"], adherence="medium"),
        ],
    },
    "drought_2": {
        "seed": 311697229,
        "made": "2026-12-25",
        "frame": CHAMBER,
        "chunks": [
            chunk(
                "Dust", 45, "a duduk begins at once with a thin questioning phrase, then only dry plucked notes answer", [
                    "solo duduk, thin and far away, short questioning phrases with long rests",
                    "cello pizzicato, dry single notes at irregular moments",
                    "D phrygian mode with E flat, 60 BPM", "bare, brittle, uneasy", "very few notes",
                    "dry close sound",
                ], without=["steady beat", "drone", "rich chords"]),
            chunk(
                "Dry bed", 40, "the plucked notes go on alone, a viola harmonic hangs above them", [
                    "cello pizzicato, dry single notes at irregular moments", "one thin viola harmonic",
                    "D phrygian mode with E flat, 60 BPM", "waiting for something", "very few notes",
                ], without=["steady beat", "rich chords"], adherence="medium"),
            chunk(
                "Outro", 35, "the duduk asks once more, nothing answers, silence", [
                    "solo duduk, one last thin phrase", "a last dry plucked note", "slow fade to silence",
                ], without=["steady beat"], adherence="medium"),
        ],
    },
    "passage": {
        "seed": 1187268136,
        "made": "2026-12-25",
        "frame": CHAMBER,
        "chunks": [
            chunk(
                "Below", 70, "low strings creep between D and E flat, slowly swelling and sinking, no melody", [
                    "low cellos and contrabass clarinet, soft dissonant long notes between D2 and A3",
                    "slow swells of a cluster D, E flat, A", "key of D minor, free time, no pulse",
                    "tense, holding one's breath", "dark, muffled",
                ], without=["high notes", "steady beat", "melody"]),
            chunk(
                "Still below", 75, "the cluster grows a little, falls back and fades to silence", [
                    "low cellos and contrabass clarinet, soft dissonant long notes",
                    "slow swells, long rests between them", "key of D minor, free time, no pulse",
                    "tense, dark, muffled", "slow fade to silence at the end",
                ], without=["high notes", "steady beat", "melody"], adherence="medium"),
        ],
    },
    "sluice": {
        "seed": 305454892,
        "made": "2026-12-25",
        "frame": CHAMBER,
        "chunks": [
            chunk(
                "Theme", 50, "a bass clarinet begins at once with a slow worried melody, an old man alone", [
                    "solo bass clarinet, low and breathy, a slow worried melody in short phrases with rests",
                    "felt piano, single low notes", "key of D minor, 60 BPM",
                    "chords D minor, G minor, B flat major, A major",
                    "cellos hold soft low chords", "lonely, humane, waiting",
                ]),
            chunk(
                "Pressure", 50, "low strings swell in long waves under the clarinet, something large is waiting", [
                    "long swelling waves of low strings", "solo bass clarinet, short phrases with rests",
                    "felt piano, single low notes", "key of D minor, 60 BPM",
                    "chords G minor, D minor, A major", "weight behind a wall",
                ], adherence="medium"),
            chunk(
                "Outro", 40, "the clarinet repeats one phrase and falls silent, the last chord stays open and fades", [
                    "solo bass clarinet, one last phrase", "low strings, an open chord of A that does not resolve",
                    "slow fade to silence",
                ], adherence="medium"),
        ],
    },
    "surge": {
        "seed": 408811729,
        "joint": (32.0, 145.0),
        "made": "2026-12-25",
        "frame": CHAMBER,
        "chunks": [
            chunk(
                "Rise", 45, "cellos begin at once with a fast restless ostinato, the low choir swells above it", [
                    "fast restless ostinato of cellos and violas, repeated sixteenth notes D F D E flat",
                    "key of D minor, 120 BPM", "wordless low male choir, humming, long swelling chords",
                    "double basses on D", "urgent, dread, rising water", "chamber orchestra, driving strings",
                ], without=["lyrics", "solo singer", "slow drone"]),
            chunk(
                "Flood", 55, "the ostinato thickens, the choir and strings swell in long waves, chords change", [
                    "fast restless string ostinato, fuller", "wordless low male choir, long swelling chords",
                    "chords D minor, B flat major, G minor, A major", "key of D minor, 120 BPM",
                    "urgent, swelling, never arriving",
                ], without=["lyrics", "solo singer", "slow drone"]),
            chunk(
                "Flood goes on", 50, "the same ostinato and choir go on at full strength without an ending", [
                    "fast restless string ostinato", "wordless low male choir, long swelling chords",
                    "chords D minor, B flat major, G minor, A major", "key of D minor, 120 BPM",
                    "urgent, goes on without an ending",
                ], without=["lyrics", "solo singer", "slow drone", "fade out"]),
        ],
    },
    "truth": {
        "seed": 1243749092,
        "made": "2026-12-25",
        "frame": CHAMBER,
        "chunks": [
            chunk(
                "After", 45, "low strings begin at once with a slow chorale, relief after danger", [
                    "string chorale, cellos and violas, slow warm chords", "key of D minor, 60 BPM",
                    "chords D minor, B flat major, F major, C major", "relief and loss, humane",
                    "warm middle register",
                ]),
            chunk(
                "Motif", 60, "the dulcimer plays the four notes D F E A over the chorale, the harmony turns to D major", [
                    "solo hammered dulcimer (tsymbaly) with soft mallets, a slow tender melody from the notes D F E A",
                    "string chorale, warm", "chords B flat major, C major, D major", "60 BPM",
                    "open, tender, hopeful",
                ], adherence="medium"),
            chunk(
                "Outro", 40, "single dulcimer notes over a quiet D major chord that fades to silence", [
                    "solo hammered dulcimer (tsymbaly) with soft mallets, single notes",
                    "strings hold a quiet D major chord", "at peace", "slow fade to silence",
                ], adherence="medium"),
        ],
    },
    "silence": {
        "seed": 1506169842,
        "made": "2026-12-25",
        "frame": CHAMBER,
        "chunks": [
            chunk(
                "After", 45, "a lone viola begins at once with a cold slow melody, nobody answers", [
                    "solo viola without vibrato, a slow cold melody", "key of D minor, 60 BPM",
                    "very soft low cello notes", "empty room, guilt, lonely",
                ]),
            chunk(
                "Motif", 60, "a soft piano plays the three notes D F E and stops before the fourth, the viola goes on", [
                    "soft felt piano, three slow notes D F E, then a rest, again and again",
                    "solo viola, long thin notes", "key of D minor, 60 BPM", "unresolved, a thing not said",
                ], adherence="medium"),
            chunk(
                "Outro", 40, "the viola stays on the note E and fades to silence", [
                    "solo viola holds the note E, unresolved", "one last low piano note D",
                    "slow fade to silence",
                ], adherence="medium"),
        ],
    },
    "credits": {
        "seed": 1670689994,
        "made": "2026-12-25",
        "frame": CHAMBER,
        "chunks": [
            chunk(
                "Theme", 50, "the dulcimer begins at once with a slow kind folk tune over warm strings", [
                    "solo hammered dulcimer (tsymbaly) with soft mallets, a slow simple folk tune",
                    "D dorian mode, 60 BPM", "chords D minor, G major, F major, D minor",
                    "muted cellos and violas, warm soft chords in the middle register",
                    "trace of Galician folk music", "homely, tired but kind",
                ]),
            chunk(
                "Second verse", 50, "a viola joins the tune, the dulcimer plays fewer notes", [
                    "solo viola plays the tune, muted and warm",
                    "solo hammered dulcimer (tsymbaly) with soft mallets, sparse accompaniment",
                    "D dorian mode, 60 BPM", "chords D minor, C major, G major, D minor",
                    "humane, calm evening",
                ], adherence="medium"),
            chunk(
                "Outro", 40, "single dulcimer notes, the strings settle on D and fade to silence", [
                    "solo hammered dulcimer (tsymbaly) with soft mallets, single notes far apart",
                    "muted strings settle on D minor", "slow fade to silence",
                ], adherence="medium"),
        ],
    },
    # The last one, so that the others keep their serial numbers. It is mixed already, and nothing in it
    # is made more even. Its last sound is one low note that fades by itself.
    "song": {
        "take": "song.wav",
        "made": "2026-12-27",
        "evened": 0.0,
        "fades_s": 1.0,
    },
}
