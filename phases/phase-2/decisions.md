# Phase 2 decisions: danger

Base commit: `22a949c7806a422896de12f0de32ae5381b2b453`. Started: Dec 25, 2026. Committed: Dec 25, 2026.

To change a decision, name its number and say what you want instead.

| No. | Decision | Cost to change | Status |
| --- | --- | --- | --- |
| D1 | The crank gives 8 seconds of light per second | Low | Confirmed |
| D2 | Ostap rings every 45 seconds while the drought lasts | Low | Confirmed |
| D3 | Only feelers hear; guards see | Low | Confirmed |
| D4 | The heroine has the wrench and the gun with one harpoon from the start | Low | Confirmed |
| D5 | The lit lamp takes one of the six shadows of the station through a node group | Low | Confirmed |
| D6 | After a failure only hits, air and water go back: used harpoons stay used, dead enemies dead | Medium | Confirmed |
| D7 | A checkpoint counts once, and only forwards | Low | Confirmed |
| D8 | An enemy that notices her attacks a second later at the earliest | Low | Confirmed |
| D9 | Steps while crouched are heard at 1.5 metres | Low | Confirmed |
| D10 | The edge of the picture stays a little darker after each hit until the next checkpoint | Low | Confirmed |
| D11 | Where the 8 harpoons lie | Low | Confirmed |
| D12 | A flooded stove goes out and is lit again 20 seconds after the water has gone | Low | Confirmed |
| D13 | Only her own movement makes noise, climbing and falling too; blows with the wrench do not | Low | Confirmed |
| D14 | Checkpoints: behind the gate of the footbridge, behind the brickwork, on the platform of the sluice hall | Low | Confirmed |
| D15 | Feelers stay in zones 5 and 6, in a surge too | Medium | Confirmed |
| D16 | Debug keys: B rings the bell; Shift with 1 to 7 also sets the place to return to | Low | Confirmed |
| D17 | The lamp is off at first, stays on while climbing and swimming, and dims below 40 seconds of charge | Low | Confirmed |
| D18 | Two key hints: the lamp and the crank | Low | Confirmed |
| D19 | All 36 sounds are computed by scripts; the bell gives four blows per pull and ends when it no longer drowns out steps | Low | Confirmed |
| D20 | A feeler: the first harpoon drives it away for 5 seconds, the second kills it; whoever stands 0.4 metres above the water is safe | Low | Confirmed |
| D21 | The time of the enemies counts with the crowd | Low | Confirmed |
| D22 | No crosshair; the harpoon flies straight and cannot be collected again; the gun reloads by itself | Low | Confirmed |
| D23 | The water shows the light of the player's lamp | Low | Confirmed |
| D24 | A guard follows on foot only, looks only ahead on his route, and leaves for good after one hit | Low | Confirmed |
| D25 | Running past an attacking enemy costs a hit, because it aims at where she will be | Low | Confirmed |
| D26 | Nobody walks through an enemy | Low | Confirmed |
| D27 | A stove shows the key only for a damp gun | Low | Confirmed |
| D28 | Where the four feelers and three guards are, and what they do when the water rises | Low | Confirmed |

## Working time

By the clock, from the owner's message until everything stopped.

| Start | End | Time | What |
| --- | --- | --- | --- |
| Dec 25, 2026, 02:02 | Dec 25, 2026, 05:20 | 3 h 18 min | The phase, up to its commit |

## Answers before the start

The owner asked on Dec 25, 2026 to run Phase 2 right after Phase 1 and Phase 3 right after Phase 2, without stopping, so Phase 1 is not validated yet and no questions were asked. Where a question would have been asked, the option that would have been recommended was taken. These are decisions D1 to D5.

## Decisions

### D1. The crank gives 8 seconds of light per second

- **Chosen:** `crank_recharge_rate` is 8: half a minute of cranking fills an empty lamp, ten seconds give 80 seconds of light.
- **Why:** cranking is heard at 8 metres, so the player should be able to do it in short pieces between two dangers.
- **Alternatives:** a lower rate makes light more precious and the pauses longer.
- **Cost to change:** Low, one number.
- **Where:** `data/balance.tres`; [Design.md, Balance values](../../specification/Design.md#balance-values).
- **Departs from the documents:** no, it was an open question.

### D2. Ostap rings every 45 seconds

- **Chosen:** `bell_interval_s` is 45, not the proposed 90. The rhythm runs while the water state is the drought and begins anew with each one.
- **Why:** zones 5 and 6 have three pools with feelers. With 90 seconds the player would wait up to a minute and a half at each. In 6 seconds of ringing she walks 13 metres, and a pool is 7 metres long.
- **Alternatives:** 60 to 90 seconds: more waiting, more tension, fewer chances to learn the rhythm.
- **Cost to change:** Low, one number.
- **Where:** `data/balance.tres`, `autoload/quest_state.gd`.
- **Departs from the documents:** the 90 seconds were marked *(proposed)*. The stages do not exist yet, so the drought stands for stages 3 and 4.

### D3. Guards see and do not hear

- **Chosen:** only feelers react to noise. Guards react to the lamp and to movement in their line of sight.
- **Why:** the table of enemies in Design.md says so. Criterion 2.2 speaks of "enemies" that hear; it is checked with feelers.
- **Alternatives:** a guard who hears running or a shot turns around and looks.
- **Cost to change:** Low.
- **Where:** `actors/mason_guard.gd`.
- **Departs from the documents:** no.

### D4. The heroine has the gun and the wrench from the start

- **Chosen:** she begins with both, and with one harpoon in the gun. The 8 harpoons of the level come on top.
- **Why:** no document says where she finds them, and the wrench opens the gates.
- **Alternatives:** the gun lies in the level, or is empty at the start.
- **Cost to change:** Low.
- **Where:** `harpoon_start_count` in `data/balance.tres`.
- **Departs from the documents:** no.

### D5. The lamp takes a shadow place through a node group

- **Chosen:** lights outside LightGrid that cast a shadow are in the group `shadow_lights`. LightGrid counts the visible ones and gives up as many of its 6 places.
- **Why:** the signal contract had no signal for it, and a group needs no reference between the modules.
- **Alternatives:** a signal `lamp_switched` from the player.
- **Cost to change:** Low.
- **Where:** `level/light_grid.gd`, `player/player_lamp.gd`; open question 1 of Architecture.md.
- **Departs from the documents:** no, it settles the open question.

### D6. After a failure time is not turned back

- **Chosen:** the player stands at the checkpoint with all hits and full air, and the water is as it was there. What she used, found and achieved stays: used harpoons are gone, dead feelers stay dead, wounded guards stay away. The other enemies go back to where they began.
- **Why:** Design.md restores only the hits. If the harpoons came back, the pickups would have to come back too.
- **Alternatives:** everything goes back to the moment of the checkpoint, as with a save file.
- **Cost to change:** Medium.
- **Where:** `autoload/quest_state.gd`, `actors/enemy.gd`.
- **Departs from the documents:** no.

### D7. A checkpoint counts once, and only forwards

- **Chosen:** a checkpoint restores the hits when its stage is higher than the last one. Going back to an earlier one changes nothing.
- **Why:** otherwise walking to and fro over a checkpoint would heal, and Design.md allows no other healing.
- **Alternatives:** the last one passed always counts.
- **Cost to change:** Low.
- **Where:** `autoload/quest_state.gd`.
- **Departs from the documents:** no.

### D8. An enemy needs one second to be sure

- **Chosen:** the first notice starts a search. An attack starts only if the player is noticed again a second later or more.
- **Why:** the player hears or sees that she was noticed and can still stop or hide. Without it two steps in a row would start an attack.
- **Alternatives:** an attack at the first contact.
- **Cost to change:** Low, `enemy_notice_s`.
- **Where:** `actors/enemy.gd`.
- **Departs from the documents:** no.

### D9. Steps while crouched are heard at 1.5 metres

- **Chosen:** crouching makes a step quiet but not silent. Moving through water is always heard at 14 metres.
- **Why:** the documents give one radius for a step. Passing a feeler crouched is possible while it is at the other end of its pool, and otherwise the bell helps.
- **Alternatives:** no difference, or no sound at all.
- **Cost to change:** Low, `crouch_noise_radius_m`.
- **Where:** `data/balance.tres`.
- **Departs from the documents:** an addition.

### D10. The edge of the picture keeps the number of hits

- **Chosen:** after a hit the edge darkens and clears slowly, but to one third after the first hit and to two thirds after the second. It stays so until the next checkpoint. The side from which the blow came is darker for a moment.
- **Why:** there is no HUD, and she has to know that the next hit is the last one.
- **Alternatives:** the edge clears completely, as UX.md can be read too.
- **Cost to change:** Low, the exported fields of `player/player_condition.tscn`.
- **Where:** `player/player_condition.gd`, `shaders/player_view.gdshader`.
- **Departs from the documents:** no.

### D11. Where the harpoons lie

- **Chosen:** one at the lower end of the entrance tunnel, one at the fishing net on the left quay, one on the canal bed before the wheel, one behind the crates between the pools of zone 5, one at the pipes there, one outside the hideout, one behind the last gate control, one on the upper walkway.
- **Why:** three of them, with the one in the gun, are found before the first pool. That is enough for two feelers.
- **Alternatives:** any other places.
- **Cost to change:** Low, `level/pickups.tscn`.
- **Where:** `level/pickups.tscn`.
- **Departs from the documents:** no.

### D12. A flooded stove goes out

- **Chosen:** both stoves go out when the water reaches the fire, and are lit again 20 seconds after it has gone. The one in the hideout has a small warm light.
- **Why:** both stand on floors that a surge floods.
- **Alternatives:** the fire burns in every water state.
- **Cost to change:** Low.
- **Where:** `level/stove.gd`, `stove_relight_s`.
- **Departs from the documents:** an addition.

### D13. What counts as a noise

- **Chosen:** blows with the wrench make no noise for the enemies. Only movement by her own keys makes steps; being carried or pushed is silent. She runs from 3.3 m/s, halfway between walking and running. Climbing rungs sounds every half metre like a step, a fall of half a metre or more like running, and any fall into deeper water like wading.
- **Why:** the documents give radii for steps, running and water only.
- **Alternatives:** any movement counts, or falls are louder than running.
- **Cost to change:** Low.
- **Where:** `player/player_steps.gd`, `loud_drop_m`, `rung_step_length_m`.
- **Departs from the documents:** no.

### D14. Three checkpoints on the route

- **Chosen:** stage 2 behind the gate of the footbridge, stage 4 in zone 5 right behind the brickwork, stage 5 on the platform of the sluice hall. Stage 1 is the start of the level, and stage 3 begins with an event of the story in Phase 4. A checkpoint counts while the water stands still, and the one in zone 5 only in the drought.
- **Why:** the water goes back to the state it had at the checkpoint. A place that the coming water will flood would send her into an endless loop.
- **Alternatives:** a passed checkpoint counts also if the water stands still only later.
- **Cost to change:** Low.
- **Where:** `level/checkpoints.tscn`, `level/checkpoint.gd`.
- **Departs from the documents:** no.

### D15. Feelers stay in zones 5 and 6

- **Chosen:** the water in which they swim ends at the brickwork and at the gates. In a surge they rise with the water, up to the ceiling of zone 5 and over the flooded bank of zone 6.
- **Why:** Design.md names only these zones, and a feeler in the canal of the hall would change the station.
- **Alternatives:** in a surge they come into the hall.
- **Cost to change:** Medium: baker of the navigation, and the residents would have to react.
- **Where:** `tools/navigation/deep_area.gd`.
- **Departs from the documents:** no.

### D16. More keys for checking the level

- **Chosen:** B rings the bell at once. Shift with 1 to 7 also makes that place the one to return to after a failure.
- **Why:** whoever checks a zone comes back to it, and does not have to wait for Ostap.
- **Alternatives:** none needed; the keys go away in Phase 5.
- **Cost to change:** Low.
- **Where:** `level/debug_keys.gd`; [UX.md, Controls](../../specification/UX.md#controls).
- **Departs from the documents:** no.

### D17. How the lamp behaves

- **Chosen:** she carries it switched off at first. So the first yellow light can be her own, and the lantern of the guard is the first one that is not. While the lamp is empty the key F only switches it on, so that cranking always brings light. It lights about 12 metres ahead. A full lamp stops the crank. She cannot crank while climbing or swimming, but the lamp stays on, in the water too. Below 40 seconds of charge the light gets weaker, redder and flickers.
- **Why:** the documents give the charge and the crank only.
- **Alternatives:** the lamp goes out in water; the crank turns on and stays audible when the lamp is full.
- **Cost to change:** Low.
- **Where:** `player/player_lamp.gd`, `lamp_dims_below_s`.
- **Departs from the documents:** no.

### D18. Two short key hints

- **Chosen:** «F – лампа» after four seconds in darkness and «R – крутити ручку (тримати)» when the light first gets weak. Each comes once, and only for somebody who has not used the key yet.
- **Why:** UX.md asks for the first one. Without the second nobody would find the crank.
- **Alternatives:** no hint for the crank, or a list of keys in a menu.
- **Cost to change:** Low.
- **Where:** `player/player_lamp.gd`.
- **Departs from the documents:** the second hint is an addition.

### D19. How the generated sounds are made

- **Chosen:** 36 sounds in 89 files, 6 MB without compression. One pull of the bell gives four blows. The level fades the sound out in the last of the 6 seconds in which it drowns out steps, although a bell would ring on: the player has to hear when her steps count again. A limiter at −0.5 dB on the whole output keeps the bell and a shot together from distorting. Sounds that come often have up to five variants with a slightly different pitch.
- **Why:** everything in the game is generated, and nobody hears the same file five times in a row.
- **Alternatives:** recorded sounds from a library with a free licence; one blow of the bell.
- **Cost to change:** Low for one sound: change its script and run `tools/make_sounds.sh <name>`.
- **Where:** `tools/sounds/`, `audio/effects/`, `default_bus_layout.tres`.
- **Departs from the documents:** no. No person has listened to the sounds yet.

### D20. How a feeler behaves

- **Chosen:**
  1. The first harpoon drives it into its refuge for 5 seconds, the second kills it.
  2. Once it attacks, it also strikes somebody who keeps still within its reach. Keeping still helps only before that.
  3. Two feelers that hunt keep 1.2 metres apart.
  4. When the water falls it swims home first and hunts again afterwards.
  5. Whoever stands more than 0.4 metres above the water is out of its reach. The quays are lower than that at the working level, and the platform by the gates is higher even in a surge.
  6. A dead one floats for 15 seconds, then sinks and stays.
- **Why:** one harpoon buys a passage, two remove the danger, and a place that is clearly above the water is safe.
- **Alternatives:** after the first hit it attacks the place the shot came from; bodies disappear.
- **Cost to change:** Low.
- **Where:** `actors/feeler.gd`, `feeler_flee_s`, `feeler_reach_up_m`.
- **Departs from the documents:** no.

### D21. The time of the enemies counts with the crowd

- **Chosen:** the scripts of the enemies and the drawing of their bodies report their time, and the measurement adds it to the crowd's under the limit of 2.5 ms.
- **Why:** Architecture.md has one limit, "Crowd and enemies".
- **Alternatives:** a limit of their own.
- **Cost to change:** Low.
- **Where:** `actors/enemies.gd`, `tools/probe/frame_samples.gd`.
- **Departs from the documents:** no.

### D22. How the gun and the wrench are handled

- **Chosen:**
  1. No crosshair. The harpoon flies straight along the middle of the view, without falling, and vanishes after 25 metres. Water stops it after about 4 metres.
  2. The left button takes the gun out first and shoots after that. The gun reloads by itself while it is in her hands.
  3. One hand holds both: during a blow with the wrench the gun is down.
  4. The number of harpoons appears for two seconds when it changes or the gun comes out.
  5. While she swims, climbs or pulls herself over an edge the gun is away, and comes back afterwards.
  6. In zones 2, 3 and 4, and in the short passages between them, she only shows a weapon and keeps it lowered.
  7. Harpoons stay in the walls, six at most. They cannot be picked up again.
- **Why:** UX.md wants no permanent signs on the screen, and a falling harpoon could not be aimed without a mark.
- **Alternatives:** a dim dot while the gun is out; harpoons that can be collected again.
- **Cost to change:** Low.
- **Where:** `player/player_weapons.gd`, `player/harpoon.gd`, `player/weapons/`.
- **Departs from the documents:** no.

### D23. The water shows the light of the player's lamp

- **Chosen:** the shader of the water lights the murky water, the scum and the edge of the water by the lamp, and draws its glint, without its shadow.
- **Why:** the shader lights itself and knew only the station's lamps, so in zones 5 and 6 a pool looked like a black floor even with the lamp on it. A feeler's water has to be seen.
- **Alternatives:** lamps on the walls near every pool.
- **Cost to change:** Low.
- **Where:** `shaders/water.gdshader`, `level/water_surface.gd`.
- **Departs from the documents:** no.

### D24. How a guard behaves

- **Chosen:**
  1. He notices her, not the light of her lamp on a wall. With the lamp on he sees her from farther away.
  2. While he walks his route he looks ahead only, so she can come up behind him. While he searches or attacks he looks to both sides.
  3. He follows her on foot only, so rungs save her. He wades into a pool if there is no other way.
  4. He begins a blow at 1.3 metres and it reaches 1.4, so one step back in time avoids it.
  5. When the water rises he drops everything and climbs to his place above the water, and comes back when it has fallen.
  6. A wounded guard drops his hammer and never comes back.
  7. He hunts her in zones 5 and 6 only and does not follow her to the upper walkway or into the hall.
- **Why:** the player can read from his body what he will do, and there is always a way to get rid of him without a fight.
- **Alternatives:** he follows her over rungs; he comes to look at a moving patch of light.
- **Cost to change:** Low, except following over rungs: medium.
- **Where:** `actors/mason_guard.gd`, `actors/guard_way.gd`, `guard_*` in `data/balance.tres`.
- **Departs from the documents:** no.

### D25. Running past an enemy costs a hit

- **Chosen:** an enemy that attacks begins its blow when the player is within its reach, or will be 0.7 seconds later if she goes on as she does now. The blow counts by where she really is when it falls. Whoever goes straight away from an enemy is not hit.
- **Why:** aimed at where she stood, a blow always fell behind her. Simply running past everybody was the safest way through the level, and sneaking had no purpose.
- **Alternatives:** a shorter wind-up, which is harder to read; enemies that go on while they strike.
- **Cost to change:** Low.
- **Where:** `_foresee()` in `actors/enemy.gd`.
- **Departs from the documents:** no.

### D26. Nobody walks through an enemy

- **Chosen:** the player is stopped by living enemies and slides round them. They do not push her. Between an enemy and a wall she squeezes past if there is about 1.4 metres of room, so that nobody can shut her in; in a narrower place a blow with the wrench sends a guard away. Two guards or two feelers that hunt her keep apart.
- **Why:** she could walk through a guard, and two guards could stand in one place.
- **Alternatives:** bodies in the physics, which could also shut her in.
- **Cost to change:** Low.
- **Where:** `_keep_off_enemies()` in `player/player.gd`, `_crowds_another()` in `actors/enemy.gd`.
- **Departs from the documents:** an addition.

### D27. A stove shows the key only for a damp gun

- **Chosen:** «E – Висушити гарпунник» while the gun is damp, and «Тут можна висушити гарпунник» otherwise. Drying is heard as drops that hiss.
- **Why:** with a dry gun the key did nothing, and nothing showed that it had worked before.
- **Alternatives:** no text while the gun is dry; then nobody would learn what the stove is for.
- **Cost to change:** Low.
- **Where:** `level/stove.tscn`, `player/player_reach.gd`.
- **Departs from the documents:** no.

### D28. Where the enemies are

- **Chosen:**
  1. One feeler in each pool of zone 5 and two in the pool of the sluice hall, one beside the dry way and one under the platform.
  2. One guard walks between the sluice end of zone 5 and the bed of the sluice hall, one along the dry way to the gates, one on the platform. The first pool has no guard, so that the player learns the feeler alone.
  3. When the water rises, the two guards of the bed climb to the platform where the player may stand. She gets away by sneaking along the wall and letting them pass.
  4. After a failure she has 20 seconds with the lamp on at every return place before anybody can notice her, and any time in the dark.
- **Why:** each enemy can be watched alone before two come together, and every one of them can be passed. A scripted player who uses only what she can see and hear got through unnoticed from every start that was tried.
- **Alternatives:** fewer guards on the platform; guards who leave the hall for good when the water rises.
- **Cost to change:** Low, markers in one scene. The tests of sneaking then have to find their way again.
- **Where:** `actors/enemies.tscn`, `tests/test_level_enemies.gd`, `tests/test_level_sneaking*.gd`.
- **Departs from the documents:** no.

## Code review

The review ran while the enemies were still being placed in the level, on a copy of the work of that moment. First round: the `code-review` skill at level `high` and three reviewing agents (design and player experience, architecture and rules, tests) on everything from the base commit. Every finding was checked before it was acted on.

| Finding | Where | Outcome |
| --- | --- | --- |
| Whoever simply ran past the enemies was never hit: 20 blows, no hit | `actors/enemy.gd` | Fixed: the blow also aims at where she will be (D25) |
| A guard who had to drop more than 0.1 m while standing hung in the air | `actors/mason_guard.gd` | Fixed, with tests |
| A guard who went round the player could step off a ledge into deep water | `actors/mason_guard.gd` | Fixed: he steps only onto ground he can walk on, with a test |
| A guard without a route was put into deep water when the level was set at once | `actors/mason_guard.gd` | Fixed, with a test |
| Guards had no body: she ran through them, and two attacking guards stood inside each other | `player/player.gd`, `actors/enemy.gd` | Fixed (D26) |
| The number of harpoons did not appear after a shot nor when the gun came out | `player/player_weapons.gd` | Fixed, with tests |
| The text at the stove named an artillery cannon | `level/stove.tscn` | Fixed: «Висушити гарпунник» |
| The stove offered E when there was nothing to dry, and gave no answer | `level/stove.gd`, `player/player_reach.gd` | Fixed (D27), with a new sound |
| The bell sounded for 12 seconds but drowned out her steps for 6, and nobody could hear the difference | `level/bell.gd` | Fixed: it fades and ends when the masking ends (D19) |
| Whoever pressed F with an empty lamp switched it off and then cranked without getting light | `player/player_lamp.gd` | Fixed: F leaves an empty lamp on |
| Fifteen numbers of the game stood in the code | `data/balance.tres` | Fixed: they are fields of the balance file and rows in Design.md |
| The tables of modules and signals in Architecture.md lacked listeners and did not say what is still planned | `specification/Architecture.md` | Fixed |
| Climbing in `Enemy` was used by nobody but a test | `actors/enemy.gd` | Fixed: removed |
| The whiskers of a sunken feeler reached up to the surface | `actors/feeler_body.gd` | Fixed |
| Collision shapes of the player were built anew in every tick | `actors/target.gd`, `player/player.gd` | Fixed |
| The code that plays a sound was written five times | `audio/sounds.gd` | Fixed: `Sounds.play()` and `Sounds.play_at()` |
| A wounded guard at his refuge searched for a way out twice a second for good | `actors/mason_guard.gd` | Fixed |
| A change of the import settings of a sound did not make the build count as old | `tools/common.sh` | Fixed |
| Statements that did not fit the code: crank, whiskers and ledges, layers, lamps, when the gun gets damp, what a checkpoint restores | `specification/`, D13, D17, D19, D20 | Fixed |
| `CLAUDE.md` said that there are no sounds and no enemies | `CLAUDE.md` | Fixed |
| The bell does not ring when she arrives, although UX.md says so | `autoload/quest_state.gd` | Left for Phase 4: it is an event of stage 1 and stands in the Roadmap now |
| The first yellow light is her own lamp and not the lantern on the footbridge | `specification/UX.md` | Fixed in the text |
| In a surge a feeler can strike whoever stands at the gate wheels | D20 | Fixed: it reaches 0.4 m above the water, the platform is 0.5 m above it |
| Guards are weak against the wrench: her blow takes 0.27 s, his wind-up 0.7 s | `data/balance.tres` | Left: a question of feeling for your check (2.11); two numbers |
| Hall keeps references to moving parts, and the debug keys call the player | `level/hall.gd`, `level/debug_keys.gd` | Left as in Phase 1: named in Architecture.md as exceptions |

Second round: one reviewing agent on the fixes of the first round.

| Finding | Where | Outcome |
| --- | --- | --- |
| Whoever kept moving beside an attacking enemy was never struck, because it aimed only at the predicted place | `actors/enemy.gd` | Fixed: either place in reach begins a blow, with a test |
| She could walk through an enemy beside a wall and between two enemies | `player/player.gd` | Fixed, with tests; where the way is narrower than two bodies she can squeeze past (D26) |
| A wounded or idle enemy blocked a hunting one for good | `actors/enemy.gd` | Fixed: only those that hunt keep apart, with tests |
| A guard who was above the ground in the first tick could still hang in the air | `actors/mason_guard.gd` | Fixed, with a test |
| The distance between two guards stood in the code | `data/balance.tres` | Fixed: `guard_apart_m` |
| Two feelers that hunt toward each other in a narrow pool block each other while their goals stay apart | `actors/enemy.gd` | Left: they wait until the search of one of them ends |

Tests: a reviewing agent put 50 deliberate faults into the code, one at a time. The tests did not notice 20 of them; one of these is within the tolerance of its criterion.

| Finding | Where | Outcome |
| --- | --- | --- |
| No test hit a real feeler with a real weapon, and none went from her keys to a feeler that hears | `tests/test_player_and_feeler.gd` | Fixed: new file |
| The times of the states were measured on a guard and a stand-in, not on a feeler | `tests/test_feeler.gd` | Fixed |
| "No weapon fires in the station" was tried at one place per zone and never with a gun that was already out | `tests/test_player_weapons.gd` | Fixed: all tiers, the canal, the bell room, the whole baked floor, and the first step into the station |
| Drowning was tested without hits, the stove without the real gun, the bell without the crank and the shot, the crank only with the lamp off, "never comes back" for 19 seconds only | `tests/` | Fixed |
| The place of a running or wading noise was not checked, nor the count of a harpoon found with the gun away | `tests/test_player_steps.gd`, `tests/test_pickups.gd` | Fixed |
| Two tests could pass without their subject, and some loops had no end | `tests/test_enemy.gd`, `tools/test.sh` | Fixed: a file that takes longer than 15 minutes is ended and counts as not passed |
| The numbers of the criteria were taken from the balance file only | `tests/test_balance.gd` | Fixed: they also stand in a test |
| A damp gun that misfires in 21 % of the shots passes | `tests/test_player_weapons.gd` | Left: the criterion allows 3 points |

The faults that had not been noticed were then put back, and the tests notice them.

Found while everything was put together:

| Finding | Where | Outcome |
| --- | --- | --- |
| With the lanterns of the guards more than 8 lamps reached five long walls and floors, so the renderer would have left some out | `level/zones/zone_6_sluice.tscn`, `zone_7_walkway.tscn` | Fixed: each is two blocks now, and a test counts the lamps |
| The bake of the navigation reported a failure, because stoves and feelers still sounded when it ended | `tools/navigation/bake.gd` | Fixed |
| Every import ran the whole shell profile of the user, which could take minutes or hang | `tools/common.sh` | Fixed |
