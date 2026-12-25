# Measurement of the frame budget

MacBook Pro with an M1 Pro, 1920 x 1080, release build, 60 seconds after a warm-up of 5 seconds, screen unlocked, Dec 25, 2026. The five viewpoints of the hall from phase 0, with the whole level loaded and the water at the working level. Other programs were open and used 42 to 46 % of the GPU before the start.

| Build | Graphics, limit 4.5 | Pictures longer than 1/60 s, worst viewpoint, limit 1 % | Crowd, limit 2.5 | Physics and navigation, limit 1.5 | Other logic, limit 0.6 | Memory, limit 2048 | Loading, limit 10 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| before the fixes of the first review | 4.48 | 0.43 | 0.19 | 0.02 | 0.26 | 469 | 4.02, shader caches kept |
| the build of the phase | 4.26 | 0.58 | 0.20 | 0.02 | 0.25 | 490 | 9.84, first start |

Times are in milliseconds, memory in MB, loading in seconds. The last run is the one that counts.

What it does not cover: the view from the player while she walks through the other zones, and a MacBook M1. Both come later: zones get their final look in phase 5, together with the measurement on an M1.

## The run that counts

```
7007 frames in 60.0 s at 1920 x 1080, Apple M1 Pro, release build, vertical sync on
Graphics: 16885 frames in 60.0 s without presenting, 3.55 ms from frame to frame
                         average    median      99 %       max    limit
Frame time, ms              8.57      8.34     16.70     56.41
Over 1/60 s, % (worst)         -         -         -      0.58      1.0  ok
Graphics, start to end      4.26      3.85      9.32     20.32      4.5  ok
Graphics, added time        3.62      3.24      8.24     19.70           not judged
Window, start to end        4.82      4.27     11.75     23.48           varying clock, not judged
Window, added time          4.73      4.22     11.52     23.48           varying clock, not judged
Crowd                       0.20         -      0.62      3.58      2.5  ok
Physics, navigation         0.02         -      0.04      1.11      1.5  ok
Other logic                 0.25         -      0.63      3.40      0.6  ok
Render, CPU                 0.72      0.70      1.17      4.99
Drawing, main thread        8.02      7.84     16.17     55.91
Rest of the frame           0.07      0.06      0.13     23.21
This recorder               0.03      0.02      0.06      0.55
Memory, MB                     -         -         -    489.69   2048.0  ok
Load, s                        -         -         -      9.84     10.0  ok, first start, shader caches removed
Limits of graphics, crowd, physics and other logic: for the average over the viewpoints, each with equal weight
Start to end: from the first command buffer of a frame to its last, with the overlap of two frames. Added: without it
1_arrival        frame 99 % 18.50 ms, GPU 4.59 ms (median 4.10, added 3.90, window 4.99), 773 draw calls, 1472647 primitives
2_canal          frame 99 % 14.79 ms, GPU 4.47 ms (median 4.17, added 3.85, window 4.66), 616 draw calls, 1289232 primitives
3_lowest_tier    frame 99 % 13.98 ms, GPU 4.28 ms (median 3.92, added 3.68, window 4.77), 672 draw calls, 1169588 primitives
4_top_tier       frame 99 % 16.53 ms, GPU 4.75 ms (median 4.20, added 4.03, window 5.20), 612 draw calls, 547770 primitives
5_marks_wall     frame 99 % 17.19 ms, GPU 3.22 ms (median 2.85, added 2.64, window 4.48), 302 draw calls, 844961 primitives
The GPU was busy 99 % of the time in the graphics run, 55 % in the window
1_arrival        on the screen: 1368 pictures, 0.51 % stayed longer than 1/60 s, the longest 25.0 ms
2_canal          on the screen: 1414 pictures, 0.14 % stayed longer than 1/60 s, the longest 25.0 ms
3_lowest_tier    on the screen: 1429 pictures, 0.00 % stayed longer than 1/60 s, the longest 16.7 ms
4_top_tier       on the screen: 1410 pictures, 0.07 % stayed longer than 1/60 s, the longest 25.0 ms
5_marks_wall     on the screen: 1380 pictures, 0.58 % stayed longer than 1/60 s, the longest 58.3 ms
Left out: the first 1 s after each change of viewpoint. Longest frame in it: 17.32 ms in the window, 32.72 ms in the graphics run
NOTE: window run: other programs used 46 % of the GPU before the start
NOTE: other programs were busy, so the times may be too high
NOTE: graphics run: other programs used 42 % of the GPU before the start
NOTE: graphics run: 1_arrival: graphics is 4.59 ms, above 4.5
NOTE: graphics run: 4_top_tier: graphics is 4.75 ms, above 4.5
Result: every limit is kept
```
