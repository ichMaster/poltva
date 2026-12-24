# Measurements for criteria 0.2, 0.3 and 0.5

MacBook Pro with an M1 Pro, 1920 x 1080, release build, 60 seconds after a warm-up of 5 seconds. Other programs were open and used 11 to 13 % of the full speed of the GPU.

The last four full runs with an unlocked screen, in the order in which they were made. Times are in milliseconds, memory in MB, loading in seconds at a first start.

| Build | Graphics, limit 4.5 | Frame time, slowest viewpoint, limit 16.6 | Crowd, limit 2.5 | Physics and navigation, limit 1.5 | Other logic, limit 0.6 | Memory, limit 2048 | Loading, limit 10 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| before D31 | 4.88 | 23.45 | 0.18 | 0.01 | 0.23 | 499 | 7.6 |
| before D31 | 4.58 | 19.02 | 0.19 | 0.01 | 0.24 | 480 | 7.4 |
| before D31 | 4.48 | 18.82 | 0.18 | 0.01 | 0.21 | 505 | 7.4 |
| with D31, but without its formula for the sheen | 4.18 | 19.15 | 0.18 | 0.01 | 0.23 | 469 | 8.1 |

The frame time misses its limit in every run. Decision D23 in [decisions.md](../decisions.md) explains why.

The screen was locked when the final build was ready, so only its graphics could be measured. That part needs no screen.

| Final build | Graphics, limit 4.5 |
| --- | --- |
| Working water, first run | 4.28 |
| Working water, second run | 4.31 |
| Drought, for information | 3.94 |
| Surge with all lamps bright, for information | 5.15 |

## The last full run

```
9596 frames in 60.0 s at 1920 x 1080, Apple M1 Pro, release build
Graphics: 17138 frames in 60.0 s without presenting, 3.50 ms from frame to frame
                         average    median      99 %       max    limit
Frame time, ms              6.25      4.92     18.49     80.30
  slowest viewpoint            -         -     19.15         -     16.6  MISSED
Graphics, start to end      4.18      3.83      8.86     11.90      4.5  ok
Graphics, added time        3.54      3.21      7.88     11.18           not judged
Window, start to end        4.29      3.93      9.29     12.59           varying clock, not judged
Window, added time          3.90      3.64      9.03     12.59           varying clock, not judged
Crowd                       0.18         -      0.53      0.76      2.5  ok
Physics, navigation         0.01         -      0.02      0.07      1.5  ok
Other logic                 0.23         -      0.49      0.69      0.6  ok
Render, CPU                 0.60      0.56      1.63      2.76
Drawing, main thread        5.76      4.32     17.95     59.52
Rest of the frame           0.07      0.06      0.15     20.38
This recorder               0.03      0.02      0.06      0.22
Memory, MB                     -         -         -    468.50   2048.0  ok
Load, s                        -         -         -      8.07     10.0  ok, first start, shader caches removed
Limits of graphics, crowd, physics and other logic: for the average over the viewpoints, each with equal weight
Start to end: from the first command buffer of a frame to its last, with the overlap of two frames. Added: without it
1_arrival        frame 99 % 17.93 ms, GPU 4.44 ms (median 4.01, added 3.77, window 4.62), 529 draw calls, 1446789 primitives
2_canal          frame 99 % 18.83 ms, GPU 4.34 ms (median 4.01, added 3.72, window 4.43), 360 draw calls, 1285462 primitives
3_lowest_tier    frame 99 % 19.15 ms, GPU 4.17 ms (median 3.86, added 3.53, window 4.25), 447 draw calls, 1114827 primitives
4_top_tier       frame 99 % 18.16 ms, GPU 4.58 ms (median 4.14, added 3.84, window 4.59), 494 draw calls, 553609 primitives
5_marks_wall     frame 99 % 18.08 ms, GPU 3.39 ms (median 3.12, added 2.81, window 3.56), 94 draw calls, 839095 primitives
The GPU was busy 99 % of the time in the graphics run, 62 % in the window
Left out: the first 1 s after each change of viewpoint. Longest frame in it: 21.06 ms in the window, 11.76 ms in the graphics run
NOTE: window run: other programs used 52 % of the GPU before the start
NOTE: other programs were busy, so the times may be too high
NOTE: window run: 1_arrival: frame_time_p99 is 17.93 ms, above 16.6
NOTE: window run: 2_canal: frame_time_p99 is 18.83 ms, above 16.6
NOTE: window run: 3_lowest_tier: frame_time_p99 is 19.15 ms, above 16.6
NOTE: window run: 4_top_tier: frame_time_p99 is 18.16 ms, above 16.6
NOTE: window run: 5_marks_wall: frame_time_p99 is 18.08 ms, above 16.6
NOTE: graphics run: other programs used 94 % of the GPU before the start
NOTE: graphics run: 4_top_tier: graphics is 4.58 ms, above 4.5
Result: a limit is missed
```

## The graphics of the final build

```
16806 frames in 60.0 s at 1920 x 1080, Apple M1 Pro, release build
                         average    median      99 %       max    limit
Graphics, start to end      4.28      3.81      6.63     12.41      4.5  ok
Graphics, added time        3.60      3.20      6.02     11.97           not judged
1_arrival        frame 99 % 6.50 ms, GPU 4.63 ms (median 4.05, added 3.95, window -), 529 draw calls, 1446789 primitives
2_canal          frame 99 % 6.18 ms, GPU 4.57 ms (median 4.07, added 3.91, window -), 360 draw calls, 1285462 primitives
3_lowest_tier    frame 99 % 5.93 ms, GPU 4.29 ms (median 3.82, added 3.59, window -), 448 draw calls, 1116599 primitives
4_top_tier       frame 99 % 6.08 ms, GPU 4.49 ms (median 4.01, added 3.77, window -), 494 draw calls, 551120 primitives
5_marks_wall     frame 99 % 5.43 ms, GPU 3.40 ms (median 3.10, added 2.80, window -), 95 draw calls, 841541 primitives
The GPU was busy 99 % of the time in the graphics run, - % in the window
```

```
16736 frames in 60.0 s at 1920 x 1080, Apple M1 Pro, release build
                         average    median      99 %       max    limit
Graphics, start to end      4.31      3.79      7.06      9.14      4.5  ok
Graphics, added time        3.64      3.16      6.41      9.14           not judged
1_arrival        frame 99 % 6.49 ms, GPU 4.62 ms (median 4.04, added 3.94, window -), 529 draw calls, 1446789 primitives
2_canal          frame 99 % 6.22 ms, GPU 4.61 ms (median 4.08, added 3.93, window -), 359 draw calls, 1283146 primitives
3_lowest_tier    frame 99 % 6.01 ms, GPU 4.30 ms (median 3.83, added 3.61, window -), 449 draw calls, 1126778 primitives
4_top_tier       frame 99 % 6.60 ms, GPU 4.73 ms (median 4.16, added 4.01, window -), 546 draw calls, 2067562 primitives
5_marks_wall     frame 99 % 5.28 ms, GPU 3.27 ms (median 2.81, added 2.69, window -), 94 draw calls, 839095 primitives
The GPU was busy 99 % of the time in the graphics run, - % in the window
```

Surge:

```
13656 frames in 60.0 s at 1920 x 1080, Apple M1 Pro, release build
                         average    median      99 %       max    limit
Graphics, start to end      5.15      4.64      9.77     11.98      4.5  MISSED
Graphics, added time        4.45      4.01      8.93     11.75           not judged
1_arrival        frame 99 % 9.95 ms, GPU 6.03 ms (median 5.61, added 5.29, window -), 532 draw calls, 1298516 primitives
2_canal          frame 99 % 9.19 ms, GPU 5.83 ms (median 5.25, added 5.09, window -), 369 draw calls, 1343200 primitives
3_lowest_tier    frame 99 % 7.85 ms, GPU 4.95 ms (median 4.40, added 4.26, window -), 449 draw calls, 1125249 primitives
4_top_tier       frame 99 % 7.79 ms, GPU 4.67 ms (median 4.05, added 3.94, window -), 546 draw calls, 1555915 primitives
5_marks_wall     frame 99 % 7.49 ms, GPU 4.27 ms (median 3.91, added 3.69, window -), 96 draw calls, 843571 primitives
The GPU was busy 99 % of the time in the graphics run, - % in the window
The lamps were kept in the bright phase of the surge for the whole run
```
