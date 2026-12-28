# Phase 4 decisions: story

Base commit: `ea43680da32553e966c48f957354984c67327a3c`. Started: Dec 25, 2026. Committed: Dec 25, 2026.

To change a decision, name its number and say what you want instead.

| No. | Decision | Cost to change | Status |
| --- | --- | --- | --- |
| D1 | The bell is heard on arrival, 4 s after the start and then every 20 s until she has passed the guard. Before, it rang only in a drought, and she had nothing to follow | A number in `balance.tres` | Confirmed |
| D2 | The bell rings by itself in stage 2 when she has stood in the bell room for 2 s. The drought begins 45 s after she has seen that and has heard Teofila's request and Hnat's offer, and at the latest 7 minutes after she has passed the guard, so that nobody can get stuck. With 15 s a quick player lost the station two minutes after entering it, before the trade and the rumours | Two numbers | Confirmed |
| D3 | The dam cracks 3 s after Ostap has told everything, not at a fixed time. Whoever does not talk to him stays in stage 4 | Low | Confirmed |
| D4 | During the 40 seconds Ostap reminds her twice, after 15 and 28 s, instead of a clock on the screen | Low | Confirmed |
| D5 | Both choices are made with one press of E, without a question whether she is sure. The handle of the cable is at the stairs, and each of the three wheels closes all gates | Low | Confirmed |
| D6 | Who tells the truth rings the bell three times, one ring after another. Since Dec 28, 2026 twice: then the cable goes with Ostap's hut (phase 5, D118, D123) | A number | Changed with phase 5, Dec 28, 2026 |
| D7 | The surge also comes after the gates are closed, as in the table of the stages: it takes the same course through the hall as any surge, and the lowest tier comes down again unharmed. After the truth the tier breaks away 2 s after the surge has reached its height | Low | Confirmed |
| D8 | The guards of the Masons do not attack any more once the dam has cracked: they run away up the stairs. The feelers stay as they are | Low | Confirmed |
| D9 | The final shot begins 15 s after the last talk in the hall about how it has ended (after the truth see D53), so that she can ask another person, and at the latest 90 s after she has come into the hall | Two numbers | Confirmed |
| D10 | The game is also saved after the choice, so that a loaded game cannot take it back. After the final shot the saved game is deleted | Low | Confirmed |
| D11 | A failure within a session leaves what she has used and found as it is. Only a loaded game takes the equipment from the file | Low | Confirmed |
| D12 | The `stage` of a line in `lines.json` stays a note. What decides is the water and what she knows, because a stage number could contradict them. A test checks that they agree | Low | Confirmed |
| D13 | The game starts in a window, not in fullscreen. The settings change it | Low | Confirmed |
| D14 | The low-pass filter for ears under water moves to a sound bus of its own, `Ears`, so that the volumes of voices and effects can be set apart | Low | Confirmed |
| D15 | After the gates are closed the gangway breaks within a few seconds, while she still stands on the platform, and not when the surge has reached its height. So she sees what she has done | A number in the scene | Confirmed |
| D16 | Between the three rings of the truth it is quiet for 5 s, so that Ostap can be understood. Since Dec 28, 2026 there are two rings (phase 5, D118) | A number | Changed with phase 5, Dec 28, 2026 |
| D17 | 84 new lines, 250 in all, and 18 new talks. All voices are drafts from the speech synthesiser, and nobody has listened to them. The full text is in `data/lines.json` | Medium: each changed line needs its voice again | Confirmed |
| D18 | Everybody can be asked how it ended, and each of them tells it from their own side. Ostap behind the water can still be spoken to, but that does not start the final shot | Low | Confirmed |
| D19 | «Мулярі» stays as in the original concept. The usual plural is «муляри́»; the owner keeps «мулярі» | Low: the voices of the lines with this word again | Confirmed |
| D20 | The new sounds lie mostly in the low range, so that Ostap stays understandable while the dam breaks. Water and wood sound duller for it | Low | Confirmed |
| D21 | Walking moves the picture up and down a little: 2.4 cm for a step, more when she runs. There was no such movement before. It never changes where she aims, and the settings turn it off, together with the sway of the gun and the tilt after a blow | Numbers in `player/` | Confirmed |
| D22 | After loading a game the lamp is off and the gun is put away. The hits are not saved: she begins unhurt | Low | Confirmed |
| D23 | Run as a toggle: a press starts it, and it ends when she stops, crouches, swims or climbs | Low | Confirmed |
| D24 | The view shakes for 1.5 s when the dam cracks, stronger near the dam | Numbers in `player/` | Confirmed |
| D25 | Each action has one key or mouse button. A key that is taken already swaps places with the new one. Esc, F1 to F4 and the mouse wheel cannot be chosen | Low | Confirmed |
| D26 | The volume sliders are squared: half the way is 12 dB quieter, because a plain scale is hardly heard at half | Low | Confirmed |
| D27 | Larger subtitles stay as wide as before, and a line that no longer fits in two rows comes in parts. At the largest size this happens to 56 of the 250 lines | Low | Confirmed |
| D28 | The settings menu hides the game behind it. For the brightness it shows three dark squares | Low | Confirmed |
| D29 | With the lowest tier its three ladders from the quay are lost too, because they would lean on nothing. The lids over its stairs stay shut for good. The chains and winch ropes hang empty and swing for 18 s | Low | Confirmed |
| D30 | The deck creaks and sags for about 2 s before it falls, so that nobody is surprised on it. The fall hurts nobody and is no noise for enemies | Low | Confirmed |
| D31 | After the truth the residents stay on the two upper tiers for good, at their places of a surge: 11 to 16 people on the middle tier instead of 3 to 7. It is busier, but not packed | Medium: more places in `crowd.json` for a denser crowd | Confirmed |
| D32 | Once she comes back to the hall, residents speak only about the outcome until she has heard both lines about it | Low | Confirmed |
| D33 | A saved game whose water contradicts its stage is corrected and not refused: stages 3 to 5 begin in the drought, and after the choice there is the surge | Low | Confirmed |
| D34 | A failure within the first 22 s after the truth cuts off the rings that are still to come. The choice stays | Low | Confirmed |
| D35 | The final shot takes about 32 s: dark, 10.5 s of the hall, then the wall with the marks, where the new line is drawn. E or Esc held for a second goes on to the credits | Low | Confirmed |
| D36 | The new line has the date 29.X, because no document names the day. After the truth it lies 0.5 m above the highest old mark, after the silence exactly on it, with the new date beside the old one | `DAY` and `MONTH` in `level/ending/new_water_line.gd` | Confirmed |
| D37 | The channel behind the gates got rungs of its own, because nobody could get out of the water there: the platform lies 0.5 m above the surge. The gangway has rails on both sides over the channel and covers the rungs until it breaks | Low | Confirmed |
| D38 | From the two wheels farther from the gangway the wall of the gates hides its fall. She hears it, sees the handle of the cable drop, and sees the gap as soon as she takes a step | Medium: a window in the wall | Confirmed |
| D39 | The main menu also has «Титри». «Продовжити» tells the stage and the minutes played. With a broken file it stays there and leads to the offer to begin the level anew; the file is kept until then | Low | Confirmed |
| D40 | «Нова гра» asks only from stage 2 on, because in stage 1 there is nothing to lose. All questions begin on «Назад» | Low | Confirmed |
| D41 | The pause menu also opens when the window loses the focus | Low | Confirmed |
| D42 | The credits name the author, Vitalii Bondarenko. Until Dec 27, 2026 they named nobody, because no name was given and the owner left it so | Low | Changed by the owner, Dec 27, 2026 |
| D43 | The fleeing guards run slower than she does, so she can meet them on the stairs and pass them. Each is gone when she has not seen him for a moment, or at the hall end of the walkway. After a failure in stage 5 those out of her sight are gone at once | Numbers in `actors/mason_guard.gd` | Confirmed |
| D44 | After the truth Ostap walks a little more slowly than she does, needs about a minute to the hall, lets her pass, and can be spoken to only when he has arrived | A number | Confirmed |
| D45 | Hnat stands alone without his lantern after the truth. He does not sit, because his cape shows a fault in that pose | Low; the figure is due in Phase 5 | Confirmed |
| D46 | After the silence Teofila stands with the basket on the landing before the door of the upper walkway. A smaller basket stays on her table in the bell room | Low | Confirmed |
| D47 | The final shot waits until the surge stands still, so that she sees the tier break away, and it never comes in the middle of a word | Low | Confirmed |
| D48 | The place of the checkpoint of stage 5 is on the platform at (7.0, 3.0, −78.8), from where she sees the handle, the wheels and the dam: 1.3 s of running to the handle, 3 s to the wheels | Low | Confirmed |
| D49 | Stage 4 also begins in the sluice hall, if she has run through the brickwork before the water stood still. The crack comes only while she is in the sluice hall | Low | Confirmed |
| D50 | The debug keys still work in every build until Phase 5. New: F4 for the crack of the dam. A key that the player has given to an action is no debug key any more | Low | Confirmed |
| D51 | While Ostap talks to her, or she stands within 5 metres of him, the bell is silent, and his rhythm begins anew when she leaves | Low: one condition in `level/story/story.gd` | Confirmed |
| D52 | Hnat, Yurchyk and the two rumours about the outcome of the truth wait until the lowest tier has broken away. Before that both men hurry people up as in every surge | Low: the condition `tier_is_lost` in `data/talks.json` and `data/lines.json` | Confirmed |
| D53 | After the truth the end waits for Ostap: he calls to her when he has come to the hall (a new line, «Дійшов, дівчино… Сам не вірю.»), and she has 20 seconds to go to him. The limit of 90 seconds stays | Low: `ending_waits_for_ostap_s` in `data/balance.tres`, one line | Confirmed |
| D54 | At every new try of the choice Ostap says again what it is about | Low: one condition | Confirmed |
| D55 | If she has raised the water at the gates before she hears Ostap out, it begins to fall when he has finished, and the surge takes its full 40 seconds in any case | Low: one line in `level/story/story.gd` | Confirmed |

## Working time

By the clock, from the owner's message until everything stopped. The questions before the start waited for their answers from about 11:05 to 14:30, which counts.

| Start | End | Time | What |
| --- | --- | --- | --- |
| Dec 25, 2026, 11:01 | Dec 25, 2026, 18:43 | 7 h 42 min | The phase, up to its commit |
| Dec 25, 2026, 21:57 | Dec 25, 2026, 22:09 | 12 min | The owner confirms D2, D5, D10, D19, D36, D42 and D53 |
| Dec 25, 2026, 22:10 | Dec 25, 2026, 22:13 | 3 min | The owner closes Phases 1 to 4 and skips the checks that are still open. The tests before the push ran on into the time of Phase 5 |

## Answers before the start

The owner asked on Dec 25, 2026 to skip the repeated measurement of Phase 3 and to start this phase, although Phases 1 to 3 are not validated yet.

1. **Which menus and settings?** The whole set of UX.md. Sound captions stay in Phase 5, where the Roadmap has them.
2. **Does Myroslava keep a journal?** No.
3. **Gamepad support?** No, keyboard and mouse only.
4. **How is Ostap cut off?** By a gangway beside the gates. It leads from Ostap's loft to the platform at a height of 3 metres, and the bell cable runs along it. If the gates stay open, the water passes below it and Ostap leaves with everybody else. If they are closed, the water before them rises, tears away the gangway and the cable, and Ostap stays behind the water. The text of the choice stays as it is.
5. **How does the player get back to the gates after leaving through zone 5?** The drought comes back by itself. The Masons' dam holds the water, so the gates raise it only for a while. As soon as the player is in the hall in stages 3 and 4, the water falls again and zone 5 opens.
6. **What if the dam has cracked and the player does nothing?** She goes back to the checkpoint at the beginning of stage 5, right after the crack. There are only two endings, and nobody gets one by accident.
7. **What is the gun called in Ukrainian?** «Гарпунна рушниця», in speech «рушниця». The two lines with «гарпунник» change.

## Decisions

## Code review

Level: high. Range: `ea43680` to the phase commit.

The `code-review` skill at level `high` and three reviewing agents (design, player experience and texts; architecture and rules; tests) went through everything from the base commit, while another agent played the whole story through in tests. Every finding was checked before it was acted on.

| Finding | Where | Outcome |
| --- | --- | --- |
| The dam could crack while she was on the ramp out of the sluice hall, and the last stage began behind her back | `level/story/story.gd` | Fixed, with a test |
| A time of 1.7e308 seconds in a saved game was accepted, became infinite and could not be saved again | `data/save_game.gd` | Fixed: no time is longer than a hundred days; with a test |
| Five sounds of the last stage were read from the disk in the moment in which they were first heard | `level/dam.gd`, `level/gate_control.gd`, `level/gangway.gd`, `level/bell_pull.gd`, `level/lowest_tier_break.gd` | Fixed: they are loaded with the level |
| A line of an event that is not in the data was left out without a word | `level/story/story.gd`, `level/ending/ending.gd` | Fixed: it is reported as an error, and a test asks for every line |
| Story waits 6 s for the gangway to fall, a number that nothing connected with the gangway | `level/story/story.gd` | Fixed: a test compares both |
| The place from which her view shakes was written in the player's script beside the scene of the dam | `player/player.gd` | Fixed: a test compares it with the stones |
| Story holds named characters, against principle 2 | `level/story/story.gd` | Left as it is and named in Architecture.md as the third exception: who speaks a line must be found somewhere |
| Four numbers of time and distance stand in the scene of the story and one in Ostap's, not in the balance file | `level/story/story.gd`, `actors/characters/ostap.gd` | Left: they belong to sounds and to the shape of the place, not to the balance of the game |
| The signal `lost` of the lowest tier has no listener | `level/lowest_tier.gd` | Left: a test needs the moment. Architecture.md says so |
| Story looks for her zone in every tick, and the jet moves its texture in every picture | `level/story/story.gd`, `level/dam.gd` | Left: seven boxes are compared, and one number is set |
| Eleven rows and sentences of Architecture.md and two of CLAUDE.md were behind the code: listeners, the way the app starts, the flight of the guards | `specification/Architecture.md`, `CLAUDE.md` | Fixed |
| The bell rang at least twice during Ostap's long talk, although it is he who pulls the cable | `autoload/quest_state.gd`, `level/story/story.gd` | Fixed (D51), with a test |
| After the truth Hnat, Yurchyk and two residents spoke of the lost tier and of what followed while it still hung there and the bell still rang | `data/talks.json`, `data/lines.json` | Fixed (D52), with a test |
| Whoever talked to anybody in the hall after the truth never met Ostap: the end came before he did | `level/story/story.gd` | Fixed (D53), with a test |
| Ostap's words after the choice were lost for whoever ran up the stairs at once | `level/story/story.gd` | Fixed for the silence: he speaks 4.7 s after the choice instead of 6. After the truth the bell covers him until she is out of hearing, so he calls to her when he has come to the hall (D53) |
| After a missed choice nothing said why she had failed, and the second try began in silence | `level/story/story.gd` | Fixed (D54), with a test |
| Myroslava sent herself up the stairs when she had left them behind | `level/story/story.gd` | Fixed: she says it only in the sluice hall |
| With water that she had raised herself the great surge did not take place | `level/story/story.gd` | Fixed (D55), with a test |
| Hnat spoke of the five matchboxes to somebody to whom he had never offered them | `data/talks.json` | Fixed, with a test |
| «Вода тікає…» is said in a loaded game in which the water stands low already | `level/story/story.gd` | Left: it happens only if the game was left within seconds after the drought had begun, and the line tells her where to go next |
| The gangway had no rail toward the hall over the far bank, and a runner fell there | `level/gangway.gd` | Fixed |
| Design.md disagreed with the build in four places: Hnat's keys, the beginning of stage 4, what the gates hold back, the height of the new line | `specification/Design.md` | Fixed |
| After the silence the end came while she was on her way to the next person in the hall | `data/balance.tres` | Fixed: 15 s instead of 5 (D9) |
| Hnat and Ostap cannot be made out in the final shot after the truth | `level/ending/` | Left: they stand far away then; see the validation file |
| A test of the ways of the residents failed when its whole file ran: the test before it had taken the lowest tier from the hall that both share | `tests/test_crowd_ways.gd` | Fixed: it runs last |
| The reviewer of the tests put 97 faults into the code, one at a time. The tests noticed 63. Five of the others change nothing in the game and two are negligible, but 27 could matter to the player: the real files of the app, remapped keys in the game, the mouse pointer, sounds and light of the last stage, the words and the date of the endings | `tests/` | Fixed: each of the 27 has a test, and each of these tests was seen to fail with its fault. They found no further fault of the game |
| The five-minute patrol of the enemies passed only with some random seeds | `tests/test_level_enemies.gd` | Fixed: what depends on chance has set-up tests of its own, and the patrol passes with the seeds 11 to 40 |
| When a surge had fallen, two guards walked off the edge of the platform and fell 4.45 m, and with one seed one of them ended up inside the floor beside the pool | `actors/mason_guard.gd` | Fixed: they looked for their way on the mesh of the higher water. A fault from Phase 2, found by the patrol with other seeds; with a test |
| Three expectations of older tests had become looser than needed | `tests/test_level_enemies.gd`, `tests/test_level_no_traps.gd`, `tests/test_voice_player.gd` | Fixed. A limit for the depth in which guards may be could never fail either; now the tests count how long they swim |
