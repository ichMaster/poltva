"""The ten voices as sets of numbers. A new voice is a new line in SPEAKERS."""

from typing import NamedTuple


class Speaker(NamedTuple):
    pitch: float  # hertz, the middle of the voice
    span: float  # semitones between a stressed peak and the middle
    tract: float  # factor for all resonances: 1 for a man, about 1.15 for a woman, 1.3 for a child
    pace: float  # 1 is about eleven sounds a second
    pauses: float = 1.0  # factor for the length of the pauses
    openness: float = 1.1  # of the vocal folds: 0.6 pressed and bright, 2 soft and dull
    breath: float = -27.0  # noise of the breath in the voice, in decibels next to a vowel
    jitter: float = 0.006  # how uneven the periods are, as a part of the period
    shimmer: float = 0.05  # how uneven their strength is
    rough: float = 0.0  # every second period is weaker by this part
    tremble: float = 0.0  # semitones up and down
    tremble_rate: float = 5.0  # times a second
    final_drop: float = 4.0  # semitones under the middle at the end of a statement


SPEAKERS = {
    # A woman of about 30, calm and low.
    "myroslava": Speaker(pitch=182.0, span=3.6, tract=1.13, pace=1.0, openness=1.20, breath=-29.0),
    # An old woman, slow, with a slight tremble.
    "teofila": Speaker(
        pitch=168.0, span=4.2, tract=1.09, pace=0.80, pauses=1.35, openness=1.30, breath=-25.0,
        jitter=0.013, shimmer=0.11, tremble=0.55, tremble_rate=5.2,
    ),
    # A man of about 50, deep, firm and slow.
    "hnat": Speaker(
        pitch=88.0, span=3.6, tract=0.94, pace=0.87, pauses=1.15, openness=0.85, breath=-32.0, final_drop=4.5,
    ),
    # A boy of about 11, quick and high.
    "yurchyk": Speaker(
        pitch=275.0, span=5.2, tract=1.27, pace=1.13, pauses=0.75, openness=1.00, breath=-30.0, jitter=0.008,
        final_drop=3.0,
    ),
    # A man of about 65, hoarse and quiet.
    "ostap": Speaker(
        pitch=112.0, span=2.8, tract=0.99, pace=0.88, pauses=1.25, openness=1.40, breath=-15.0,
        jitter=0.022, shimmer=0.16, rough=0.12, final_drop=3.0,
    ),
    # A man of about 35, short and strict.
    "guard": Speaker(
        pitch=124.0, span=4.4, tract=1.0, pace=1.10, pauses=0.8, openness=0.65, breath=-34.0, final_drop=5.0,
    ),
    # A woman of 40.
    "resident_1": Speaker(pitch=208.0, span=4.6, tract=1.16, pace=1.03, openness=0.95, breath=-32.0),
    # A man of 30.
    "resident_2": Speaker(pitch=136.0, span=4.0, tract=1.05, pace=1.05, openness=1.05, breath=-31.0),
    # An old man: a high, thin and uneven voice.
    "resident_3": Speaker(
        pitch=152.0, span=3.4, tract=0.97, pace=0.84, pauses=1.25, openness=1.0, breath=-23.0,
        jitter=0.017, shimmer=0.13, rough=0.07, tremble=0.4, tremble_rate=4.4,
    ),
    # A girl or a young woman.
    "resident_4": Speaker(pitch=238.0, span=5.0, tract=1.20, pace=1.08, pauses=0.9, openness=1.25, breath=-28.0),
}
