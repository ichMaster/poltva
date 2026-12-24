# Measurements for criteria 0.2, 0.3 and 0.5

MacBook Pro with an M1 Pro, 1920 x 1080, release build, 60 seconds after a warm-up of 5 seconds, screen unlocked. Other programs were open.

The last eight full runs, in the order in which they were made. Times are in milliseconds, memory in MB, loading in seconds at a first start.

| Build | Graphics, limit 4.5 | Frame time with vertical sync off, slowest viewpoint, old limit 16.6 | Crowd, limit 2.5 | Physics and navigation, limit 1.5 | Other logic, limit 0.6 | Memory, limit 2048 | Loading, limit 10 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| before D31 | 4.88 | 23.45 | 0.18 | 0.01 | 0.23 | 499 | 7.6 |
| before D31 | 4.58 | 19.02 | 0.19 | 0.01 | 0.24 | 480 | 7.4 |
| before D31 | 4.48 | 18.82 | 0.18 | 0.01 | 0.21 | 505 | 7.4 |
| with D31, but without its formula for the sheen | 4.18 | 19.15 | 0.18 | 0.01 | 0.23 | 469 | 8.1 |
| 6cfc942, the build of the phase | 4.32 | 21.19 | 0.19 | 0.01 | 0.26 | 463 | 8.9 |
| 6cfc942, the build of the phase | 4.38 | 19.90 | 0.18 | 0.01 | 0.22 | 468 | 7.3 |
| with the boat between the tiers (D28) | 4.38 | 24.86 | 0.20 | 0.01 | 0.26 | 463 | 9.5 |
| the same, by the new rule of D23, vertical sync on | 4.37 | not judged | 0.18 | 0.01 | 0.23 | 456 | 10.00 |

The last run is the one that counts: it keeps every limit. The loading time varies between 7.3 s and the limit. It was measured three more times for the last build, in short runs: 8.8, 8.7 and 8.9 s.

Before the last run the frame time was judged with vertical sync off and missed its limit in every run. Decision D23 in [decisions.md](../decisions.md) explains why, and gives the rule that replaced it.

## Pictures that stayed on the screen longer than 1/60 s

In per cent, for each viewpoint, 60 seconds for all five. The rule of D23 allows 1 % with vertical sync on. The first run is of the last build, the others of the build 6cfc942.

| Run | 1_arrival | 2_canal | 3_lowest_tier | 4_top_tier | 5_marks_wall |
| --- | --- | --- | --- | --- | --- |
| The hall with the boat between the tiers, vertical sync on | 0.53 | 0.38 | 0.70 | 0.08 | 0.89 |
| The hall, vertical sync on, first run | 0.00 | 0.00 | 0.59 | 0.37 | 0.21 |
| The hall, vertical sync on, second run | 0.17 | 0.72 | 0.00 | 0.14 | 0.81 |
| The hall, vertical sync off | 15.29 | 17.06 | 19.73 | 20.21 | 8.17 |
| The hall, vertical sync off | 13.60 | 13.93 | 12.33 | 13.95 | 12.87 |
| Nothing, vertical sync off | 11.64 | 10.04 | 13.09 | 13.35 | 13.31 |

## Graphics in the other water states, for information

| Water | Graphics |
| --- | --- |
| Drought | 3.94 |
| Surge with all lamps bright | 5.15 |

## The run that counts

```
6267 frames in 60.0 s at 1920 x 1080, Apple M1 Pro, release build, vertical sync on
Graphics: 16516 frames in 60.0 s without presenting, 3.63 ms from frame to frame
                         average    median      99 %       max    limit
Frame time, ms              9.58     10.45     19.52     81.70
Over 1/60 s, % (worst)         -         -         -      0.89      1.0  ok
Graphics, start to end      4.37      3.95      9.43     35.11      4.5  ok
Graphics, added time        3.71      3.32      8.44     35.11           not judged
Window, start to end        4.95      4.29     12.54     18.66           varying clock, not judged
Window, added time          4.76      4.20     12.23     18.66           varying clock, not judged
Crowd                       0.18         -      0.54      4.73      2.5  ok
Physics, navigation         0.01         -      0.02      2.87      1.5  ok
Other logic                 0.23         -      0.59      6.25      0.6  ok
Render, CPU                 0.65      0.61      1.23      3.85
Drawing, main thread        9.09     10.00     18.64     81.13
Rest of the frame           0.09      0.06      0.15     27.71
This recorder               0.03      0.03      0.06      2.91
Memory, MB                     -         -         -    456.27   2048.0  ok
Load, s                        -         -         -     10.00     10.0  ok, first start, shader caches removed
Limits of graphics, crowd, physics and other logic: for the average over the viewpoints, each with equal weight
Start to end: from the first command buffer of a frame to its last, with the overlap of two frames. Added: without it
1_arrival        frame 99 % 17.70 ms, GPU 4.64 ms (median 4.19, added 3.94, window 5.17), 530 draw calls, 1447549 primitives
2_canal          frame 99 % 17.13 ms, GPU 4.73 ms (median 4.27, added 4.08, window 4.84), 359 draw calls, 1284262 primitives
3_lowest_tier    frame 99 % 21.33 ms, GPU 4.34 ms (median 3.92, added 3.73, window 4.85), 449 draw calls, 1125054 primitives
4_top_tier       frame 99 % 17.61 ms, GPU 4.87 ms (median 4.53, added 4.13, window 5.17), 549 draw calls, 2065684 primitives
5_marks_wall     frame 99 % 21.98 ms, GPU 3.28 ms (median 2.86, added 2.68, window 4.71), 95 draw calls, 685440 primitives
The GPU was busy 99 % of the time in the graphics run, 49 % in the window
1_arrival        on the screen: 1322 pictures, 0.53 % stayed longer than 1/60 s, the longest 75.0 ms
2_canal          on the screen: 1320 pictures, 0.38 % stayed longer than 1/60 s, the longest 25.0 ms
3_lowest_tier    on the screen: 1280 pictures, 0.70 % stayed longer than 1/60 s, the longest 33.3 ms
4_top_tier       on the screen: 1210 pictures, 0.08 % stayed longer than 1/60 s, the longest 25.0 ms
5_marks_wall     on the screen: 1130 pictures, 0.89 % stayed longer than 1/60 s, the longest 79.2 ms
Left out: the first 1 s after each change of viewpoint. Longest frame in it: 22.89 ms in the window, 13.82 ms in the graphics run
NOTE: window run: other programs used 65 % of the GPU before the start
NOTE: other programs were busy, so the times may be too high
NOTE: graphics run: other programs used 55 % of the GPU before the start
NOTE: graphics run: 1_arrival: graphics is 4.64 ms, above 4.5
NOTE: graphics run: 2_canal: graphics is 4.73 ms, above 4.5
NOTE: graphics run: 4_top_tier: graphics is 4.87 ms, above 4.5
Result: every limit is kept
```

## The two full runs of the build 6cfc942, by the old rule

```
7582 frames in 60.0 s at 1920 x 1080, Apple M1 Pro, release build
Graphics: 16613 frames in 60.0 s without presenting, 3.61 ms from frame to frame
                         average    median      99 %       max    limit
Frame time, ms              7.92      7.59     17.68     56.02
  slowest viewpoint            -         -     21.19         -     16.6  MISSED
Graphics, start to end      4.32      3.83      9.62     13.25      4.5  ok
Graphics, added time        3.65      3.20      8.62     12.99           not judged
Window, start to end        7.50      7.44     12.27     17.37           varying clock, not judged
Window, added time          6.69      6.67     11.89     16.75           varying clock, not judged
Crowd                       0.19         -      0.47      1.85      2.5  ok
Physics, navigation         0.01         -      0.02      0.20      1.5  ok
Other logic                 0.26         -      0.52      1.60      0.6  ok
Render, CPU                 0.69      0.66      1.34      5.91
Drawing, main thread        7.35      6.81     17.09     44.54
Rest of the frame           0.11      0.07      0.33     36.58
This recorder               0.03      0.03      0.07      0.91
Memory, MB                     -         -         -    463.28   2048.0  ok
Load, s                        -         -         -      8.90     10.0  ok, first start, shader caches removed
Limits of graphics, crowd, physics and other logic: for the average over the viewpoints, each with equal weight
Start to end: from the first command buffer of a frame to its last, with the overlap of two frames. Added: without it
1_arrival        frame 99 % 21.19 ms, GPU 4.64 ms (median 4.15, added 3.95, window 5.36), 529 draw calls, 1446789 primitives
2_canal          frame 99 % 13.58 ms, GPU 4.53 ms (median 4.10, added 3.90, window 8.45), 359 draw calls, 1283146 primitives
3_lowest_tier    frame 99 % 16.26 ms, GPU 4.25 ms (median 3.89, added 3.62, window 8.15), 446 draw calls, 1126020 primitives
4_top_tier       frame 99 % 14.76 ms, GPU 4.73 ms (median 4.12, added 3.97, window 8.80), 546 draw calls, 1554976 primitives
5_marks_wall     frame 99 % 14.55 ms, GPU 3.43 ms (median 2.88, added 2.81, window 6.74), 94 draw calls, 839095 primitives
The GPU was busy 99 % of the time in the graphics run, 83 % in the window
1_arrival        on the screen: 870 pictures, 15.29 % stayed longer than 1/60 s, the longest 50.0 ms
2_canal          on the screen: 844 pictures, 17.06 % stayed longer than 1/60 s, the longest 50.0 ms
3_lowest_tier    on the screen: 887 pictures, 19.73 % stayed longer than 1/60 s, the longest 33.3 ms
4_top_tier       on the screen: 866 pictures, 20.21 % stayed longer than 1/60 s, the longest 41.7 ms
5_marks_wall     on the screen: 783 pictures, 8.17 % stayed longer than 1/60 s, the longest 33.3 ms
Left out: the first 1 s after each change of viewpoint. Longest frame in it: 33.10 ms in the window, 11.56 ms in the graphics run
NOTE: other programs were busy, so the times may be too high
NOTE: window run: 1_arrival: frame_time_p99 is 21.19 ms, above 16.6
NOTE: graphics run: other programs used 95 % of the GPU before the start
NOTE: graphics run: 1_arrival: graphics is 4.64 ms, above 4.5
NOTE: graphics run: 2_canal: graphics is 4.53 ms, above 4.5
NOTE: graphics run: 4_top_tier: graphics is 4.73 ms, above 4.5
Result: a limit is missed
```

```
9742 frames in 60.0 s at 1920 x 1080, Apple M1 Pro, release build
Graphics: 16394 frames in 60.0 s without presenting, 3.66 ms from frame to frame
                         average    median      99 %       max    limit
Frame time, ms              6.16      4.86     18.95     64.76
  slowest viewpoint            -         -     19.90         -     16.6  MISSED
Graphics, start to end      4.38      3.92      9.71     16.08      4.5  ok
Graphics, added time        3.72      3.30      8.62     15.40           not judged
Window, start to end        4.42      4.05      9.75     16.96           varying clock, not judged
Window, added time          4.01      3.71      9.26     16.26           varying clock, not judged
Crowd                       0.18         -      0.34      3.36      2.5  ok
Physics, navigation         0.01         -      0.02      0.19      1.5  ok
Other logic                 0.22         -      0.41      2.39      0.6  ok
Render, CPU                 0.59      0.55      1.14      2.67
Drawing, main thread        5.66      4.26     18.38     56.12
Rest of the frame           0.08      0.06      0.24     26.68
This recorder               0.03      0.02      0.05      0.30
Memory, MB                     -         -         -    468.25   2048.0  ok
Load, s                        -         -         -      7.32     10.0  ok, first start, shader caches removed
Limits of graphics, crowd, physics and other logic: for the average over the viewpoints, each with equal weight
Start to end: from the first command buffer of a frame to its last, with the overlap of two frames. Added: without it
1_arrival        frame 99 % 18.86 ms, GPU 5.06 ms (median 4.35, added 4.30, window 4.72), 529 draw calls, 1446789 primitives
2_canal          frame 99 % 19.90 ms, GPU 4.46 ms (median 4.09, added 3.83, window 4.61), 359 draw calls, 1283146 primitives
3_lowest_tier    frame 99 % 18.60 ms, GPU 4.12 ms (median 3.84, added 3.51, window 4.29), 420 draw calls, 1122238 primitives
4_top_tier       frame 99 % 18.34 ms, GPU 4.82 ms (median 4.24, added 4.11, window 4.77), 548 draw calls, 2062212 primitives
5_marks_wall     frame 99 % 19.88 ms, GPU 3.45 ms (median 3.10, added 2.85, window 3.69), 94 draw calls, 839095 primitives
The GPU was busy 99 % of the time in the graphics run, 65 % in the window
1_arrival        on the screen: 978 pictures, 13.60 % stayed longer than 1/60 s, the longest 41.7 ms
2_canal          on the screen: 976 pictures, 13.93 % stayed longer than 1/60 s, the longest 58.3 ms
3_lowest_tier    on the screen: 981 pictures, 12.33 % stayed longer than 1/60 s, the longest 41.7 ms
4_top_tier       on the screen: 982 pictures, 13.95 % stayed longer than 1/60 s, the longest 29.2 ms
5_marks_wall     on the screen: 979 pictures, 12.87 % stayed longer than 1/60 s, the longest 37.5 ms
Left out: the first 1 s after each change of viewpoint. Longest frame in it: 42.68 ms in the window, 21.97 ms in the graphics run
NOTE: window run: other programs used 54 % of the GPU before the start
NOTE: other programs were busy, so the times may be too high
NOTE: window run: 1_arrival: frame_time_p99 is 18.86 ms, above 16.6
NOTE: window run: 2_canal: frame_time_p99 is 19.90 ms, above 16.6
NOTE: window run: 3_lowest_tier: frame_time_p99 is 18.60 ms, above 16.6
NOTE: window run: 4_top_tier: frame_time_p99 is 18.34 ms, above 16.6
NOTE: window run: 5_marks_wall: frame_time_p99 is 19.88 ms, above 16.6
NOTE: graphics run: other programs used 62 % of the GPU before the start
NOTE: graphics run: 1_arrival: graphics is 5.06 ms, above 4.5
NOTE: graphics run: 4_top_tier: graphics is 4.82 ms, above 4.5
Result: a limit is missed
```
