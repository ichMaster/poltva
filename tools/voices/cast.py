"""Who speaks the recordings, and how each line is to be said.

The voices were designed for this game with ElevenLabs from the descriptions below. They belong to
the account that made them; from the same description comes a similar voice, not the same one.
"""

from typing import NamedTuple


class Voice(NamedTuple):
    id: str  # in ElevenLabs, where it is named "Poltva <speaker>"
    manner: str  # stands before every line
    mood: str  # follows it where DIRECTIONS has nothing for the line
    model: str  # that designed the voice
    seed: int
    guidance: float  # how closely it kept to the description
    preview: int  # which of its three proposals
    description: str


# Every description begins with this: the voices speak plain Ukrainian, no accent of any kind.
_NATIVE = (
    "Native Ukrainian speaker, born and raised in Ukraine, speaks only Ukrainian, in clear standard "
    "Ukrainian pronunciation, with no foreign accent and no English or Russian accent."
)
_QUALITY = "Studio quality, dry close-microphone recording, no music, no background noise."

VOICES = {
    "myroslava": Voice(
        "mfHGsQrONZPxgIBicZDm", "deep, calm alto voice", "dry", "eleven_ttv_v4", 101, 7.5, 2,
        f"{_NATIVE} Female, in her early 30s. {_QUALITY} "
        "Persona: experienced storm-drain walker. Emotion: calm, dry, brave. A lower-pitched, "
        "slightly husky female voice. She speaks briefly and evenly, without hurry and without "
        "theatrics, with quiet irony and some hidden tension.",
    ),
    "teofila": Voice(
        "KMxFr9IZAVivA1g0oi93", "old woman, slow", "warm", "eleven_ttv_v4", 101, 7.5, 0,
        f"{_NATIVE} Female, about 78 years old. {_QUALITY} "
        "Persona: old bell-ringer, a grandmother going deaf. Emotion: warm, kind, stubborn. A "
        "soft, worn, slightly trembling old woman's voice. She speaks unhurriedly but steadily, a "
        "little too loudly, like someone who hears badly, with a sing-song melody.",
    ),
    "hnat": Voice(
        "wsJ5f1hLTXjJcuSd38Eb", "very deep bass voice, slow, commanding", "calm, polite", "eleven_ttv_v4", 104, 7.5, 2,
        f"{_NATIVE} Male, in his mid 50s. {_QUALITY} "
        "Persona: head of the guild of masons. Emotion: authoritative, polite, unhurried. A very "
        "deep, heavy, resonant chest voice, a true low bass with little rise and fall. He speaks "
        "slowly and convincingly, like a man used to being obeyed, courteous on the surface, never "
        "shouting, no cartoon villain.",
    ),
    "yurchyk": Voice(
        "koHgMGvRjjW0OKHAcrus", "light, bright voice", "quick, cheeky", "eleven_ttv_v4", 101, 7.5, 2,
        f"{_NATIVE} Male, 19 years old. {_QUALITY} "
        "Persona: young street seller of maps. Emotion: cheeky, quick, cheerful. A light, high, "
        "bright tenor voice, a little scratchy. He speaks fast, praises his goods loudly, jokes "
        "and is always bargaining.",
    ),
    "ostap": Voice(
        "Dogna9wH4Dp6tapNjgZT", "old, hoarse voice", "quiet, tired", "eleven_ttv_v4", 101, 7.5, 2,
        f"{_NATIVE} Male, about 65 years old. {_QUALITY} "
        "Persona: solitary keeper of old sluice gates. Emotion: tired, gentle, precise. A quiet, "
        "hoarse, breathy old man's voice of medium-low pitch, unused to talking after years "
        "alone. He speaks calmly, at a measured but steady pace, and chooses each word exactly.",
    ),
    "guard": Voice(
        "OGKFovjWJ2uMAbsi9kTw", "low, gruff voice", "bored", "eleven_ttv_v4", 101, 7.5, 2,
        f"{_NATIVE} Male, in his late 30s. {_QUALITY} "
        "Persona: guard at a footbridge on a long shift. Emotion: bored, suspicious, gruff. A "
        "flat, slightly nasal baritone with a rough edge. He speaks in short, clipped, lazy "
        "phrases, dropping the pitch at the end.",
    ),
    "resident_1": Voice(
        "JuNHsPw7Yx7XQE5GjsZD", "lively market woman", "gossiping", "eleven_ttv_v4", 101, 7.5, 2,
        f"{_NATIVE} Female, in her mid 40s. {_QUALITY} "
        "Persona: fishwoman who gossips. Emotion: lively, indignant, warm. A strong, full, "
        "slightly shrill female voice of medium pitch. She speaks quickly and expressively, with "
        "big melody, like a market woman telling news to a neighbour.",
    ),
    "resident_2": Voice(
        "Tfcu1iPvIrJjK4Lg9P68", "warm baritone, friendly trader", "matter-of-fact", "eleven_ttv_v4", 101, 7.5, 2,
        f"{_NATIVE} Male, in his mid 30s. {_QUALITY} "
        "Persona: trader in oil and rags. Emotion: practical, friendly, a bit sly. A smooth, "
        "warm, round baritone voice. He speaks at a brisk conversational pace, relaxed, with a "
        "hint of a smile.",
    ),
    "resident_3": Voice(
        "KRFDhRreSPsKtaGdcecO", "old man, creaky voice", "grumbling, sure of himself", "eleven_ttv_v4", 101, 7.5, 0,
        f"{_NATIVE} Male, about 80 years old. {_QUALITY} "
        "Persona: grumbling old-timer. Emotion: grumpy, sure of himself, mysterious. A thin, "
        "high, creaky, cracked old man's voice that wavers. He speaks at a steady pace and "
        "grumbles, stretching some words.",
    ),
    "resident_4": Voice(
        "XCbgRWDfb8ico5vPRDw0", "young woman", "frightened, excited", "eleven_ttv_v4", 101, 7.5, 2,
        f"{_NATIVE} Female, about 20 years old. {_QUALITY} "
        "Persona: young laundress who loves scary stories. Emotion: excited, frightened, curious. "
        "A light, high, airy girlish voice. She speaks fast, almost in a whisper of excitement, "
        "breathless.",
    ),
}

# How a line is said, where it is not the usual mood of its speaker. The directions are in English
# and change the sound, never the words. "low" and "quiet" make Myroslava creak and Yurchyk sound
# like a grown man, and "shouting" lifts Ostap by more than an octave: other words serve better.
DIRECTIONS = {
    "guard_surge_01": "raising his voice over rushing water, grim",
    "guard_surge_02": "raising his voice over rushing water, firm",
    "guard_mark_01": "calling out sharply, suspicious",
    "guard_mark_02": "impatient, suspicious",
    "guard_mark_03": "suspicious, a little amused",
    "guard_weapon_01": "stern warning",
    "guard_right_01": "suspicious",
    "guard_story_01": "interested",
    "guard_story_02": "low, worried",
    "guard_story_03": "grumbling, then giving an order",
    "guard_story_04": "matter-of-fact, showing the way",
    "guard_story_05": "matter-of-fact, showing the way",
    "guard_story_06": "dismissive",
    "guard_reminds_01": "annoyed, showing the way",
    "guard_wrong_01": "annoyed",
    "guard_wrong_02": "annoyed, tired",
    "guard_drought_01": "stern",
    "guard_drought_02": "dry",
    "teofila_surge_01": "hushed, full of awe",
    "teofila_surge_02": "reassuring",
    "teofila_bell_01": "evasive",
    "teofila_bell_02": "friendly, inviting",
    "teofila_bell_03": "pleading gently",
    "teofila_ledger_01": "proud",
    "teofila_ledger_02": "worried",
    "teofila_ledger_03": "solemn, sad",
    "teofila_ledger_04": "puzzled",
    "teofila_food_02": "loud, indignant",
    "teofila_food_03": "offended, muttering",
    "teofila_secret_01": "whispering in alarm",
    "teofila_secret_02": "whispering slyly",
    "teofila_drought_03": "quiet, uneasy",
    "teofila_short_01": "scolding kindly",
    "teofila_alone_01": "caught off guard, evasive",
    "teofila_truth_01": "overjoyed, amazed",
    "teofila_truth_02": "puzzled, cheerful",
    "teofila_truth_03": "deeply moved",
    "teofila_truth_04": "solemn, relieved",
    "teofila_truth_05": "hopeful",
    "teofila_silence_01": "content, a little puzzled",
    "teofila_silence_03": "hurt, stubborn",
    "teofila_silence_04": "sad, to herself",
    "hnat_surge_01": "loud and calm, speaking to a crowd",
    "hnat_surge_03": "loud, urgent but controlled",
    "hnat_offer_02": "low, persuasive",
    "hnat_offer_04": "coldly amused",
    "hnat_canal_01": "persuasive, proud",
    "hnat_canal_02": "cold, certain",
    "hnat_canal_03": "dismissive",
    "hnat_wall_01": "polite warning",
    "hnat_wall_02": "smooth, evasive",
    "hnat_wall_03": "ending the talk coldly",
    "hnat_known_01": "low, insinuating",
    "hnat_known_02": "quiet threat",
    "hnat_known_03": "impatient under the politeness",
    "hnat_truth_01": "broken, bitter",
    "hnat_truth_02": "broken, honest",
    "hnat_truth_03": "heavy with guilt",
    "hnat_truth_04": "bitter, resigned",
    "hnat_silence_01": "satisfied",
    "hnat_silence_02": "knowing, ironic",
    "hnat_silence_03": "generous, self-satisfied",
    "hnat_silence_05": "quiet warning",
    "yurchyk_surge_01": "shouting over rushing water, excited",
    "yurchyk_surge_02": "shouting, praising his goods",
    "yurchyk_maps_01": "shouting, praising his goods",
    "yurchyk_maps_04": "with mock innocence",
    "yurchyk_wall_01": "whispering like a conspirator",
    "yurchyk_wall_02": "excited, confiding",
    "yurchyk_wall_03": "hinting",
    "yurchyk_wall_04": "indignant",
    "yurchyk_top_01": "dreaming aloud",
    "yurchyk_top_03": "curious, shy",
    "yurchyk_top_04": "disappointed, then careless",
    "yurchyk_drought_01": "excited, then groaning",
    "yurchyk_drought_02": "excited",
    "yurchyk_short_01": "shouting, praising his goods",
    "yurchyk_short_02": "shouting, praising his goods",
    "yurchyk_short_03": "shouting, praising his goods",
    "yurchyk_sold_02": "triumphant",
    "yurchyk_poor_02": "firm, cheeky",
    "yurchyk_truth_01": "breathless, upset",
    "yurchyk_truth_02": "breathless, excited",
    "yurchyk_truth_03": "breathless, astonished",
    "yurchyk_truth_04": "disappointed",
    "yurchyk_truth_05": "downcast",
    "yurchyk_silence_01": "excited, relieved",
    "yurchyk_silence_03": "puzzled, uneasy",
    "ostap_surge_01": "calling across the water, calm",
    "ostap_surge_02": "quiet, at peace",
    "ostap_surge_03": "calling across the water, gentle",
    "ostap_guessed_01": "startled, almost whispering",
    "ostap_guessed_02": "sighing, fond",
    "ostap_alive_01": "moved",
    "ostap_first_01": "wary, almost whispering",
    "ostap_first_03": "wry",
    "ostap_bell_01": "embarrassed",
    "ostap_bell_02": "bitter",
    "ostap_bell_03": "hushed, uneasy",
    "ostap_drought_02": "kind",
    "ostap_short_01": "gentle",
    "ostap_short_02": "shy",
    "ostap_short_03": "wry",
    "ostap_wait_01": "calling after her, anxious",
    "ostap_crack_01": "alarmed, calling out",
    "ostap_hurry_01": "urgent, calling out over roaring water",
    "ostap_hurry_02": "urgent, calling out over roaring water",
    "ostap_truth_01": "deeply moved, relieved",
    "ostap_came_01": "out of breath, moved",
    "ostap_silence_01": "calling across the water, resigned, gentle",
    "ostap_dam_01": "grave",
    "ostap_dam_02": "bitter",
    "ostap_dam_03": "grave, precise",
    "ostap_dam_04": "grave, precise",
    "ostap_dam_05": "quiet, heavy",
    "ostap_dam_06": "flat, bitter",
    "ostap_dam_07": "resigned, gentle",
    "ostap_now_01": "urgent, calling out",
    "ostap_now_02": "urgent, calling out",
    "ostap_among_01": "overwhelmed, quiet",
    "ostap_among_02": "wry",
    "ostap_among_03": "wondering",
    "ostap_among_04": "thoughtful",
    "ostap_among_05": "at peace",
    "ostap_left_01": "touched, gentle",
    "ostap_left_02": "calm, reassuring",
    "ostap_left_03": "wry, bitter",
    "ostap_left_04": "quiet, sad",
    "myroslava_mark_04": "unsure",
    "myroslava_quiet_01": "respectful",
    "myroslava_quiet_02": "doubtful",
    "myroslava_bell_02": "slow, firm and very clear, to someone hard of hearing",
    "myroslava_ledger_01": "careful",
    "myroslava_ledger_02": "careful",
    "myroslava_food_02": "patient, firm and very clear, to someone hard of hearing",
    "myroslava_secret_01": "confiding",
    "myroslava_secret_03": "honest",
    "myroslava_offer_02": "sceptical",
    "myroslava_masons_01": "sceptical",
    "myroslava_masons_02": "sceptical",
    "myroslava_wall_02": "sceptical",
    "myroslava_known_01": "guarded",
    "myroslava_known_02": "guarded, cold",
    "myroslava_maps_01": "amused",
    "myroslava_maps_02": "amused",
    "myroslava_top_02": "a little sad",
    "myroslava_stairs_01": "worried",
    "myroslava_stairs_02": "tense, afraid",
    "myroslava_ostap_01": "soft, knowing",
    "myroslava_ostap_02": "gentle",
    "myroslava_ostap_03": "gentle",
    "myroslava_cable_02": "reproachful",
    "myroslava_arrival_01": "thinking aloud",
    "myroslava_alone_01": "puzzled, thinking aloud",
    "myroslava_drought_01": "uneasy, thinking aloud",
    "myroslava_bricks_01": "thinking aloud",
    "myroslava_crack_01": "tense, breathing fast",
    "myroslava_truth_01": "tense, out of breath",
    "myroslava_silence_01": "saddened",
    "myroslava_end_truth_01": "moved",
    "myroslava_end_truth_02": "moved",
    "myroslava_end_silence_01": "heavy with guilt",
    "myroslava_end_silence_02": "heavy with guilt",
    "myroslava_dam_01": "tense, listening",
    "myroslava_dam_02": "tense",
    "myroslava_dam_03": "soft, worried",
    "myroslava_alive_01": "firm and very clear, to someone hard of hearing",
    "myroslava_basket_01": "loud and sad, to someone hard of hearing",
    "myroslava_basket_02": "loud and sad, to someone hard of hearing",
    "myroslava_keys_01": "cold",
    "myroslava_keys_02": "cold, accusing",
    "myroslava_higher_01": "gentle",
    "myroslava_people_01": "warm",
    "myroslava_matches_01": "coldly refusing",
    "myroslava_rescue_01": "doubtful",
    "myroslava_rescue_02": "evasive, guilty",
    "myroslava_deep_01": "honest, a little afraid",
    "myroslava_deep_02": "firm, promising",
    "myroslava_epilogue_truth_01": "calm narration, close to the listener, relieved",
    "myroslava_epilogue_truth_02": "calm narration, close to the listener",
    "myroslava_epilogue_truth_03": "calm narration, close to the listener",
    "myroslava_epilogue_truth_04": "calm narration, close to the listener, hopeful",
    "myroslava_epilogue_silence_01": "calm narration, close to the listener, subdued",
    "myroslava_epilogue_silence_02": "calm narration, close to the listener, subdued",
    "myroslava_epilogue_silence_03": "calm narration, close to the listener, sad",
    "myroslava_epilogue_silence_04": "calm narration, close to the listener, bitter",
    "resident_1_bricks_01": "indignant",
    "resident_1_ladders_01": "warning",
    "resident_1_surges_01": "alarmed",
    "resident_1_neighbours_01": "relieved",
    "resident_2_door_01": "annoyed",
    "resident_2_poor_02": "mocking",
    "resident_2_gate_01": "serious",
    "resident_2_bricks_01": "ironic",
    "resident_2_walled_01": "impressed",
    "resident_3_gates_01": "low, mysterious",
    "resident_3_keeper_01": "triumphant",
    "resident_4_maps_01": "mocking, cheerful",
    "resident_4_name_01": "frightened, confiding",
    "resident_4_quiet_01": "anxious",
}
DIRECTIONS |= {
    f"myroslava_intro_{at:02d}": "calm narration, conversational pace, close to the listener" for at in range(1, 15)
}

# Words that the model reads wrongly in a line in spite of the stress sign, in the letters of the
# International Phonetic Alphabet.
SOUNDS = {
    "resident_4_wheel_01": {"ви́коли": "/ˈʋɪkolɪ/", "Ко́лесо": "/ˈkɔlɛsɔ/"},
    # Without this щ loses its second half.
    "resident_4_name_01": {"Ще́дрий": "/ˈʃtʃɛdrɪj/"},
    "yurchyk_top_03": {"що": "/ʃtʃɔ/", "ще": "/ʃtʃɛ/"},
    "myroslava_top_02": {"дощ": "/dɔʃtʃ/"},
}


def direction(line):
    """The words in brackets that stand before the text of a line."""
    voice = VOICES[line["speaker"]]
    return f"[{voice.manner}, {DIRECTIONS.get(line['id'], voice.mood)}]"
