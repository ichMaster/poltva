# Processor times, not yet a measurement for the criteria

Dec 25, 2026, Apple M1 Pro, 1920 × 1080. The screen was locked during the whole phase. macOS shows no pictures then, so neither the length of the frames nor the graphics could be measured, and `tools/measure.sh` does not count such a run. Other programs were busy as well, so the times are rather too high. Milliseconds per frame on average.

| Run | Crowd and enemies, limit 2.5 | Physics and navigation, limit 1.5 | Other logic, limit 0.6 | Memory in MB, limit 2048 |
| --- | --- | --- | --- | --- |
| Release build, 60 s, working level | 0.39 | 0.05 | 0.47 | 523 |
| Release build, 5 minutes, all water states | 0.44 | 0.07 | 0.63 | 506 |
| Debug run, 5 minutes, all water states | 0.50 | 0.07 | 0.69 | 548 |

"Crowd and enemies" holds the 30 residents with their rumours, the five named characters, three guards and four feelers.

"Other logic" is above its limit in the runs in which the water moves, and below it with calm water. The scripts of this phase do not cause it: without the crowd, the characters and the enemies the scripts of the level take about 0.3 ms on this machine, most of it for lamps, haze and the surface of the water, which are older. Only a measurement with an unlocked screen and nothing else running can tell whether the limit is really missed.

Both runs of 5 minutes ended without an error or a warning in the log (criterion C-3).
