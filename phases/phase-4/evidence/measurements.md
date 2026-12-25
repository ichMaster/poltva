# Measurements

## Performance

Not measured. The screen of the development machine was locked during the last hours of the phase, and macOS shows no pictures then, so `tools/measure.sh` does not count. What is known from the end of [Phase 3](../../phase-3/evidence/measurements.md): everything kept its limit except graphics (4.55 ms of 4.5) and late pictures (1.50 % of 1 %), on a GPU that other programs used at 61 %.

One figure came close to its limit in the runs for the logs below: the time of the remaining game logic, 0.56 ms of 0.6 on average in a run of one minute, at the wall with the marks 0.74 ms. While two copies of the game ran at the same time it was 0.60 to 0.68 ms in the release build. Other programs used the processor in all of these runs, so none of them counts. Crowd and enemies took 0.48 ms of 2.5, physics and navigation 0.05 of 1.5, memory was 554 MB of 2,048.

New in this phase and never measured: the surge of stage 5 with the jet of the broken dam, the fall of the lowest tier, the residents crowded on the middle tier after the truth, and the final shot.

## Length of the stages

Game time in minutes from the automated playthroughs, Dec 25, 2026. "Shortest" goes straight from one event to the next, without enemies. "Curious" sneaks past all seven enemies and takes most of the talks and finds that are not needed. The final shot adds half a minute.

| Stage | Shortest, truth | Shortest, silence | Curious, truth | Curious, silence | Aim in UX.md |
| --- | --- | --- | --- | --- | --- |
| 1. Entrance | 0.8 | 0.8 | 0.9 | 0.9 | 2 |
| 2. Station | 2.6 | 2.6 | 5.3 | 5.3 | 5 |
| 3. Drought | 0.9 | 0.9 | 1.3 | 1.3 | 4 |
| 4. Sluice | 2.2 | 2.2 | 3.1 | 3.1 | 4 |
| 5. Great surge | 1.8 | 1.2 | 2.4 | 1.6 | 3 |
| Together | 8.4 | 7.8 | 13.0 | 12.1 | 18 |

The walker never stops to look around. If the time spent walking is taken as 1.8 to 2 times as long for a person, and up to 3 minutes are added for failed sneaking, a playthrough takes 13 to 21 minutes. That factor is an assumption; criterion 4.8 is checked by the owner. After these runs the time between the last talk in the hall and the final shot was raised from 5 to 15 seconds.

## Logs

Criterion C-3, on the final state of the code, Dec 25, 2026, with a locked screen:

| Run | Result |
| --- | --- |
| `tools/measure.sh --soak 5`, the built app | 5 minutes without errors or warnings, 523 MB, loaded in 4.2 s |
| `tools/measure.sh --soak 5 --debug`, with the additional checks | 5 minutes without errors or warnings, 563 MB, loaded in 4.1 s |
| `build/Poltva.app` with the main menu for 20 s, and `godot --path . -- --game` for 35 s | No messages in the log |
