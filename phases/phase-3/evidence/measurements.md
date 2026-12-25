# Measurements

## After the phase, with an unlocked screen

Dec 25, 2026, 10:04 to 10:08, Apple M1 Pro, 1920 × 1080, `tools/measure.sh --first-start`: release build of the commit of this phase, working level, two runs of 60 s, first start with empty shader caches. Other programs used 61 % of the GPU, and the processor was busy as well, so the times are too high.

| Part | Result | Limit | |
| --- | --- | --- | --- |
| Crowd and enemies | 0.42 ms | 2.5 ms | Kept (criterion 3.4) |
| Physics and navigation | 0.05 ms | 1.5 ms | Kept |
| Other logic | 0.46 ms | 0.6 ms | Kept |
| Memory | 528 MB | 2048 MB | Kept |
| Loading, first start | 9.66 s | 10 s | Kept |
| Graphics | 4.55 ms | 4.5 ms | Missed, on a busy GPU |
| Late pictures, worst viewpoint | 1.50 % | 1 % | Missed at two viewpoints of five, on a busy GPU |

The load only makes times longer, so what kept its limit keeps it. Whether graphics and late pictures keep theirs has to be measured again on an idle machine. The owner postponed that on Dec 25, 2026. The player's lamp (`--lamp`) has not been measured yet.

## During the phase, with a locked screen

Dec 25, 2026, Apple M1 Pro, 1920 × 1080. The screen was locked during the whole phase. macOS shows no pictures then, so neither the length of the frames nor the graphics could be measured, and `tools/measure.sh` does not count such a run. Other programs were busy as well, so the times are rather too high. Milliseconds per frame on average.

| Run | Crowd and enemies, limit 2.5 | Physics and navigation, limit 1.5 | Other logic, limit 0.6 | Memory in MB, limit 2048 |
| --- | --- | --- | --- | --- |
| Release build, 60 s, working level | 0.39 | 0.05 | 0.47 | 523 |
| Release build, 5 minutes, all water states | 0.44 | 0.07 | 0.63 | 506 |
| Debug run, 5 minutes, all water states | 0.50 | 0.07 | 0.69 | 548 |

"Crowd and enemies" holds the 30 residents with their rumours, the five named characters, three guards and four feelers.

"Other logic" is above its limit in the runs in which the water moves, and below it with calm water. The scripts of this phase do not cause it: without the crowd, the characters and the enemies the scripts of the level take about 0.3 ms on this machine, most of it for lamps, haze and the surface of the water, which are older. Only a measurement with an unlocked screen and nothing else running can tell whether the limit is really missed.

Both runs of 5 minutes ended without an error or a warning in the log (criterion C-3).
