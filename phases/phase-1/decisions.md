# Phase 1 decisions: grey box

Base commit: `d00b2f18bf97a15e1135a13833e53241877b6954`. Started: Dec 24, 2026. Committed: Dec 25, 2026.

To change a decision, name its number and say what you want instead.

| No. | Decision | Cost to change | Status |
| --- | --- | --- | --- |
| D1 | The seven zones lie in one line along the canal: tunnel, footbridge, hall, passage, sluice, with the walkway above the passage | High | Confirmed |
| D2 | Zone 5 begins at the far arch of the hall, behind the fish cages, and is the bricked-up continuation of the canal | High | Confirmed |
| D3 | The gap in the brickwork is 0.9 × 1.1 m: she crawls through it crouched, and it is under water at the working level | Low | Confirmed |
| D4 | The bell room and the door of the upper walkway are at the middle tier, 5.6 m | High | Confirmed |
| D5 | The way out of zone 5 at the hall end is a shaft and a corridor to a hole in the end wall, from which one can only drop into the hall | Medium | Confirmed |
| D6 | The entrance tunnel falls from 3.1 m to 0.3 m, so its upper end stays dry in a surge | Medium | Confirmed |
| D7 | A wall with a low gate closes the footbridge in a surge | Low | Confirmed |
| D8 | Two long ladders lead from the quay straight to the middle tier | Medium | Confirmed |
| D9 | Lids close the stairs from the middle tier down to the lowest tier in a surge; from below one still gets out | Medium | Confirmed |
| D10 | The platform of the sluice hall is 3.0 m high; the hideout on the far bank is flooded in a surge | Medium | Confirmed |
| D11 | Each of the three gates requests one water state | Low | Confirmed |
| D12 | Speeds and sizes of the heroine | Low | Confirmed |
| D13 | Until Phase 2 the heroine carries a plain light that is always on | Low | Confirmed |
| D14 | The zones except the hall are Godot scenes of simple blocks, not Blender models | Medium | Confirmed |
| D15 | The app starts the game; the free camera and the measurements stay as a separate scene that holds the whole level | Low | Confirmed |
| D16 | Debug keys work in the release build | Low | Confirmed |
| D17 | The ferry crosses only with somebody on board, and can be called from the other jetty | Low | Confirmed |
| D18 | The lowest tier rises in 15 s and comes down once the water has left its beams | Low | Confirmed |
| D19 | The homes on the lowest tier are low huts with sewn roofs | Medium | Confirmed |
| D20 | A short press of C keeps her crouched, a long one only while the key is held | Low | Confirmed |
| D21 | The mouse belongs to the game from the start; Esc frees it | Low | Confirmed |
| D22 | How she behaves at the edges of water and on rungs | Low | Confirmed |
| D23 | Unseen walls stand where the hall has no rail, and the homes are closed | Low | Confirmed |
| D24 | The one-way door slides aside, and from the hall it says why it stays shut | Low | Confirmed |
| D25 | The entrance tunnel: marks in a shaft in the right wall, today's mark in orange, grey-blue light | Low | Confirmed |
| D26 | In a drought the pools of zone 5 are 1.1 m deep, so she wades through them | Medium | Confirmed |
| D27 | The canal was cleared for the route: the wheel moved and its struts raised, a fish cage moved | Low | Confirmed |
| D28 | Paths for characters: into the water one way, no path in the pools of a drought | Low | Confirmed |
| D29 | Outside the hall the hall's mist, lamp shadows and most glints are switched off | Low | Confirmed |
| D30 | Prompts are short Ukrainian texts after the key E | Low | Confirmed |
| D31 | The numbers of movement, the gates and the door are in the balance file too | Low | Confirmed |
| D32 | Whoever leaves the sluice hall through zone 5 without a drought cannot get back to the gates | Medium | Confirmed |

## Working time

By the clock, from the owner's message until everything stopped.

| Start | End | Time | What |
| --- | --- | --- | --- |
| Dec 24, 2026, 22:34 | Dec 25, 2026, 02:02 | 3 h 28 min | The phase, up to its commit |

## Answers before the start

1. **What the boat is for.** It is a ferry across the canal. The player boards from the jetty, presses E, and it crosses in a few seconds to the right quay and back. In a drought it lies on the bed and cannot be used; in a surge it does not carry, but one can climb into it from the water.
2. **What happens to the lowest tier in a surge.** It rises by itself, about 0.7 m, as soon as the surge starts, and stays dry. Ladders and bridges no longer reach it, so the player cannot get there. The homes on it are made lower. Residents at the winches come in Phase 3.
3. **Diving.** None. The heroine swims only on the surface, so the entrance of zone 5 is closed while it is under water. She is under water only when the water floods the passage up to its ceiling; the 20 seconds of air come in Phase 2.
4. **When characters switch to the next navigation mesh.** When the water rises, at once, at the start of the transition; when it falls, at the end. Whoever is below when the water begins to rise goes to the nearest exit.

## The owner's instructions on the way

1. **Dec 25, 2026: phases 2 and 3 follow without a stop.** As soon as Phase 1 is committed, Phase 2 starts, and Phase 3 right after it, although the phase before is not validated yet. No questions are asked before their start: the recommended option is chosen and recorded as a decision. Nothing is pushed before the owner has validated the phases.

## Decisions

### D1. The zones lie in one line

- **Chosen:** all zones share the coordinates of the hall. Along z: entrance tunnel 96.5 … 36.5, footbridge 36.5 … 26.5, hall 22.5 … −22.5, passage −26.5 … −76.5, sluice hall −76.5 … −101.5. The upper walkway lies above the passage and leads back to the hall. The numbers are in [plan.md](plan.md).
- **Why:** the canal then runs straight from the dam through the sluice hall and the passage into the station, as the story says, and the loop closes without corridors that the design does not name.
- **Alternatives:** a passage with bends, which hides the far end from view but makes the 25 metres to an exit longer.
- **Cost to change:** High, because every connection depends on it.
- **Where:** `level/zones/`, [Level layout](../../specification/Design.md#level-layout).
- **Departs from the documents:** no.

### D2. Where zone 5 begins

- **Chosen:** at the arch at the far end of the hall, where the canal comes in. The Masons' brickwork closes the canal tunnel there.
- **Why:** "behind the fish cages the player finds fresh brickwork and a passage". The cages of Phase 0 stand in the canal at this end, and the bed leads straight to it.
- **Alternatives:** a hole in the side wall of the canal, low and hard to find.
- **Cost to change:** High.
- **Where:** `level/zones/zone_5_passage.tscn`.
- **Departs from the documents:** no.

### D3. The gap in the brickwork

- **Chosen:** 0.9 m wide and 1.1 m high, at the bed. The player crouches to get through. At the working level its upper edge is 0.35 m under water, so it is closed without a door.
- **Why:** the heroine does not dive (answer 3), and the entrance of zone 5 is open only in a drought.
- **Alternatives:** a gap of full height with something that closes it when the water rises.
- **Cost to change:** Low.
- **Where:** `level/zones/zone_5_passage.tscn`, [Walls, doors and exits](../../specification/Design.md#walls-doors-and-exits).
- **Departs from the documents:** no.

### D4. Doors at the middle tier

- **Chosen:** the bell room lies behind the end wall at the arrival end, the upper walkway behind the far end wall, both 5.6 m up at the middle tier, on the right gallery.
- **Why:** both must have an exit in a surge, when everything below 2.5 m is flooded and the lowest tier is closed. The middle tier is the lowest floor of the hall that stays open in all three states.
- **Alternatives:** the top tier, 8.8 m, which makes the walkway longer to reach and higher above the water.
- **Cost to change:** High: holes in the brick shell of the hall, landings, stairs of zone 6.
- **Where:** `openings` in `level/hall_layout.json`.
- **Departs from the documents:** no.

### D5. The way out of zone 5 at the hall end

- **Chosen:** rungs lead from the passage through a shaft to a floor 3.1 m high, and a short corridor to a hole in the end wall of the hall. From there one drops to the quay or, in a surge, into the water, and swims to a ladder. Nobody can climb up to the hole from the hall.
- **Why:** the design asks for rungs to a floor above the surge level at both ends. A way that also leads in would let the player pass the brickwork at any water level.
- **Alternatives:** a door that opens only from inside, like the one of the upper walkway.
- **Cost to change:** Medium.
- **Where:** `level/zones/zone_5_passage.tscn`, `openings` in the layout file.
- **Departs from the documents:** no; it fills in a *(proposed)* item.

### D6. The entrance tunnel falls

- **Chosen:** the floor falls evenly from 3.1 m at the upper end to the level of the footbridge, 2.8 m over 56 m. The upper end stays dry in a surge: whoever is in zones 1 or 2 then waits there. The grate at the end is closed, so criterion 1.3 is met for these zones by a dry place and not by a way out of the level.
- **Why:** every zone needs a floor above the water in every state, and a storm drain falls toward its canal anyway.
- **Alternatives:** a level tunnel with rungs to a floor above the surge.
- **Cost to change:** Medium.
- **Where:** `level/zones/zone_1_tunnel.tscn`.
- **Departs from the documents:** no.

### D7. How the footbridge closes

- **Chosen:** a wall with a gate 2 m high crosses the chamber. In a surge the deck is 2.2 m under water and the upper edge of the gate 0.2 m, so nobody gets through. The gate stands open until the guard comes in Phase 3.
- **Why:** the table of water states closes the footbridge in a surge. Without the wall the heroine could swim over it.
- **Alternatives:** the gate shuts by itself when a surge starts.
- **Cost to change:** Low.
- **Where:** `level/zones/zone_2_footbridge.tscn`.
- **Departs from the documents:** no.

### D8. Long ladders to the middle tier

- **Chosen:** at both ends of the left gallery an upright ladder leads from the quay past the lowest tier to the middle tier.
- **Why:** in a surge the lowest tier is closed and its ladders end below it. Whoever swims in the hall would have no way out of the water.
- **Alternatives:** iron rungs in the side walls with a small bridge to the tier.
- **Cost to change:** Medium.
- **Where:** `long_ladders` in the layout file, `tools/blender/hall_tiers.py`.
- **Departs from the documents:** adds something that the design does not name.

### D9. Lids over the stairs of the lowest tier

- **Chosen:** as soon as a surge starts, lids close the three openings in the middle tier above the stairs from the lowest tier. From above they are a floor. Whoever is still on the lowest tier climbs out through them.
- **Why:** without them the player could walk down to the lowest tier in a surge, although the table says it is closed; a plain closed lid would trap whoever is below.
- **Alternatives:** the lowest tier counts as open for those who come from above.
- **Cost to change:** Medium.
- **Where:** `level/zones/zone_3_hall.tscn`, `level/lowest_tier.gd`.
- **Departs from the documents:** adds something that the design does not name.

### D10. Heights in the sluice hall

- **Chosen:** the side with the controls, the bell cable and the stairs is a platform at 3.0 m. The far bank with Ostap's hideout is at 0.3 m, so a surge floods it.
- **Why:** the player must always be able to leave, while a surge cuts Ostap off.
- **Alternatives:** both banks low, and the player leaves by swimming to the stairs.
- **Cost to change:** Medium.
- **Where:** `level/zones/zone_6_sluice.tscn`, [The choice](../../specification/Design.md#the-choice).
- **Departs from the documents:** in two points of [The choice](../../specification/Design.md#the-choice). The bell cable hangs over the dry platform, so closed gates would not cover it. And open gates mean the full surge, which floods Ostap's bank, although he should be able to leave then. Nothing depends on it before Phase 4; it is open question 3 in Design.md.

### D11. What the three gates do

- **Chosen:** each gate has its own hand wheel and requests one state: drought, working level, surge. A plate with water marks beside it shows which. The leaf of the gate for the current state is raised.
- **Why:** three gates and three states, and it can be read without text.
- **Alternatives:** the number of raised gates sets the level.
- **Cost to change:** Low.
- **Where:** `level/gate_control.gd`.
- **Departs from the documents:** no.

### D12. Speeds and sizes of the heroine

- **Chosen:** walking 2.2 m/s, running 4.4, crouched 1.2, wading 1.4, swimming 1.5, climbing 1.5. She is 1.7 m tall, 1.0 m crouched, walks over steps of 0.35 m and climbs out of the water over edges up to 0.45 m. From 0.25 m of water she wades, from 1.2 m she swims.
- **Why:** running from the middle of zone 5, 25 m, takes about 6 seconds and swimming about 17, both well within the 40 seconds of a transition.
- **Alternatives:** any other numbers; they are all in `data/balance.tres`.
- **Cost to change:** Low.
- **Where:** `data/balance.tres`, [Balance values](../../specification/Design.md#balance-values).
- **Departs from the documents:** no, the numbers are new.

### D13. A plain light until Phase 2

- **Chosen:** the heroine carries a weak light without shadow that is always on and needs no charge.
- **Why:** the lamp with its charge and crank belongs to Phase 2, but the tunnel, the passage and the hall in a drought are too dark to judge the route without light.
- **Alternatives:** brighter lamps in all zones.
- **Cost to change:** Low; Phase 2 replaces it.
- **Where:** `player/player.tscn`.
- **Departs from the documents:** no.

### D14. How the grey box is made

- **Chosen:** zones 1, 2 and 4 to 7 are Godot scenes made of one kind of block with a size and a colour, with a line at every metre. The hall keeps its models from Phase 0.
- **Why:** blocks can be moved and resized in the editor at once, and Phase 5 replaces them by models anyway.
- **Alternatives:** Blender scripts for all zones now.
- **Cost to change:** Medium.
- **Where:** `level/blocks/`, `level/zones/`.
- **Departs from the documents:** principle 4 of Architecture.md asks for a Blender script for every model. Blocks are not models, and the text of the scenes is in the repository.

### D15. What the app starts

- **Chosen:** the app starts the game with the player at the entrance of zone 1. The free camera and the measuring tools of Phase 0 are in a second scene with the same level.
- **Why:** measurements then include all zones, and the owner starts the game with a double click.
- **Alternatives:** separate apps.
- **Cost to change:** Low.
- **Where:** `level/start.tscn`, `level/game.tscn`, `level/probe.tscn`.
- **Departs from the documents:** no.

### D16. Debug keys in the release build

- **Chosen:** F1, F2 and F3 switch the water state and Shift with a number goes to a zone, also in the release build, until Phase 5.
- **Why:** the owner checks each phase in the release build.
- **Alternatives:** only in the debug build.
- **Cost to change:** Low.
- **Where:** `level/debug_keys.gd`.
- **Departs from the documents:** no.

### D17. How the ferry is used

- **Chosen:** E on board starts the crossing, and only while somebody stands in the boat. E at the jetty where the boat is not calls it over. It takes 7 seconds on a straight line and carries whoever stands in it. If the water state changes on the way, the crossing is finished first. The mooring ropes are not drawn while it crosses.
- **Why:** the player can always get the boat, so it never strands them on one side.
- **Alternatives:** the boat stays where it was left; the player pulls it by a rope step by step.
- **Cost to change:** Low.
- **Where:** `level/ferry.gd`, `ferry_crossing_s`.
- **Departs from the documents:** no.

### D18. When the lowest tier moves

- **Chosen:** it rises 0.7 m within the first 15 seconds of a surge. When the water falls, it stays up until the water is 0.3 m below its beams, and then comes down in 15 seconds. The lids over its stairs open when it is down.
- **Why:** the water reaches its beams about 34 seconds after a surge starts, so it is up in good time; coming down earlier would push it into the water.
- **Alternatives:** it moves as slowly as the water.
- **Cost to change:** Low.
- **Where:** `level/lowest_tier.gd`, `lowest_tier_lift_m`, `lowest_tier_lift_s`.
- **Departs from the documents:** no.

### D19. Homes on the lowest tier

- **Chosen:** 28 low huts, 1.6 to 1.7 m high at the walkway, with roofs sewn from sailcloth and raincoats. One home of the middle tier is 0.33 m shorter, and fewer things stand beside the doors to the bell room and the upper walkway.
- **Why:** the lifted tier needs room below the middle one, and "debtors live at the bottom" shows better this way.
- **Alternatives:** homes that are folded together before a surge.
- **Cost to change:** Medium.
- **Where:** `tools/blender/props/homes.py`, `models/hall_props.glb`.
- **Departs from the documents:** no.

### D20. The crouch key

- **Chosen:** a press of C up to 0.3 s switches crouching on or off; a longer press crouches only while it is held.
- **Why:** UX.md leaves "hold or toggle" to the settings, which come in Phase 4. This way both work without a setting.
- **Alternatives:** only hold, or only toggle.
- **Cost to change:** Low.
- **Where:** `player/player.gd`, `crouch_tap_s`.
- **Departs from the documents:** no.

### D21. The mouse

- **Chosen:** the game takes the mouse as soon as it starts. Esc gives it back, a click takes it again. Cmd+Q closes the game; there is no menu yet.
- **Why:** there is no menu yet, and the player should be able to look around at once.
- **Alternatives:** a start screen with one button.
- **Cost to change:** Low.
- **Where:** `player/player.gd`.
- **Departs from the documents:** UX.md gives Esc to the pause menu, which comes in Phase 4.

### D22. Edges of water and rungs

- **Chosen:** she climbs out of the water by swimming against an edge, without a key. She cannot crouch where that would put her eyes under water. On rungs she lets go when the rising water reaches her chest, and swims. Rungs are taken by walking against them, and also by stepping off the edge above them.
- **Why:** with rising water behind her the player should not look for keys.
- **Alternatives:** E for every rung and every edge.
- **Cost to change:** Low.
- **Where:** `player/player.gd`.
- **Departs from the documents:** no; UX.md does not say it.

### D23. Unseen walls in the hall

- **Chosen:** where the edge of a deck has no rail in the model, an unseen wall 1 m high stops the player. The homes are closed: nobody walks in. Struts, posts, buckets and the stove pipe do not stop her.
- **Why:** falling through between decking and wall leads nowhere, and small solid things catch a player who only walks past.
- **Alternatives:** rails in the model, which take triangles that the tiers do not have.
- **Cost to change:** Low.
- **Where:** `level/hall_ground.gd`, `level/zones/zone_3_hall.tscn`.
- **Departs from the documents:** no.

### D24. The one-way door

- **Chosen:** the leaf slides aside within 1.5 seconds and stays open. From the hall the prompt says «Відчиняється з іншого боку».
- **Why:** the player should learn that it is a door and not a wall, and look for another way.
- **Alternatives:** no prompt from the hall.
- **Cost to change:** Low.
- **Where:** `level/one_way_door.gd`, `door_open_s`.
- **Departs from the documents:** no.

### D25. The entrance tunnel

- **Chosen:** the tunnel is straight, and the lantern of the footbridge is a small point of light from the first step. The water marks are in a shaft in the right wall, 2.5 m before the footbridge, at their true heights. Today's mark, the working level, is an orange plate. The light there is weak and grey-blue, so that the guard's lantern is the first yellow light. A line on the left wall shows how high surges come. In zone 2 the guard has a small platform with a bench.
- **Why:** the first yellow light leads the player, and the guard asks for a mark that has to be read off the wall. The shaft gives the reason why marks of the canal can be seen in a tunnel that lies higher.
- **Alternatives:** a bend that hides the lantern at first; marks painted on the wall without their true heights.
- **Cost to change:** Low.
- **Where:** `level/zones/zone_1_tunnel.tscn`, `zone_2_footbridge.tscn`.
- **Departs from the documents:** Design.md said "around the bend the first yellow light appears". It now says "far ahead".

### D26. The pools of zone 5

- **Chosen:** the deep pools hold 1.1 m of water in a drought. She wades through them, because she swims from 1.2 m. Between z −56 and −76 there is no light at all.
- **Why:** the way out of a pool must stay simple in a rising flood, and the far half is meant for the lamp of Phase 2.
- **Alternatives:** deeper pools that she must swim.
- **Cost to change:** Medium: the floor, the navigation and perhaps the feelers.
- **Where:** `level/zones/zone_5_passage.tscn`.
- **Departs from the documents:** no. **For Phase 2:** feelers never leave the water, but there is no swimming path in these pools yet; see D28.

### D27. Changes in the canal of the hall

- **Chosen:** the water wheel stands 0.7 m further from the end wall and its struts are 0.37 m above the working level. One fish cage stands 2.5 m further along.
- **Why:** the struts closed the bed on the way to zone 5, and the cage stood in front of the canal stairs. The wheel stood against the wall, so whoever was before the brickwork when a surge came was held there until the water fell. The tests of the whole level found this.
- **Alternatives:** the player crouches under the struts; the wheel is narrower.
- **Cost to change:** Low.
- **Where:** `water_wheel` in the layout file, `tools/blender/props/canal.py`.
- **Departs from the documents:** no.

### D28. Paths for characters

- **Chosen:** a character can go into the water from a floor up to 1.0 m above it, one way. A swimmer needs 0.25 m of air above the surface, as much as the arch behind the footbridge leaves in a surge. Parts of the map that nothing reaches are left out. Water shallower than 1.2 m is ground, not water, so the pools of zone 5 have no swimming path in a drought.
- **Why:** one map serves residents, guards and feelers through its layers, and it must not promise ways that a body cannot take.
- **Alternatives:** a separate map for each kind of character.
- **Cost to change:** Low: change the numbers and bake again, 20 seconds.
- **Where:** `tools/navigation/`, `level/level_navigation.gd`.
- **Departs from the documents:** no.

### D29. The look outside the hall

- **Chosen:** the mist of the hall fades out within 3 m of its ends, lamps cast no shadow when the nearest one is more than 20 m away, and the water outside the hall shows glints of the 8 nearest lamps of the zones.
- **Why:** the other zones are narrow and dark, and these effects cost time where nobody sees them.
- **Alternatives:** the same effects everywhere, in Phase 5.
- **Cost to change:** Low.
- **Where:** `level/hall_atmosphere.gd`, `level/light_grid.gd`, `level/water_surface.gd`.
- **Departs from the documents:** no.

### D30. Prompts

- **Chosen:** a prompt is the key and a verb: «E – Переправитися», «Покликати човен», «Осушити канал», «Встановити робочий рівень», «Підняти воду», «Відчинити». At the shut door the text stands without a key.
- **Why:** the gates request a state, and the player must know which before turning a wheel that takes 40 seconds.
- **Alternatives:** only the key, with the meaning in the world.
- **Cost to change:** Low.
- **Where:** the scenes that hold an `Interactable`.
- **Departs from the documents:** no. The language of the interface is still an open question in UX.md.

### D31. Movement numbers in the balance file

- **Chosen:** acceleration, floating, drag in the water and the times for climbing out are also fields of `balance.tres`, with her width, the steepest slope, the times of the gates and of the door and the height at which the lowest tier comes down. Only the mouse sensitivity stays with the player, because it becomes a setting.
- **Why:** criterion C-5, and the owner can tune how movement feels in one file.
- **Alternatives:** these numbers stay beside the code that uses them.
- **Cost to change:** Low.
- **Where:** `data/balance.tres`, [Balance values](../../specification/Design.md#balance-values).
- **Departs from the documents:** no.

### D32. Back to the gates

- **Chosen:** nothing was built for this case. From the sluice hall the player can climb down, swim through zone 5 and drop into the hall also at the working level. Then zone 5 is closed behind her, and if she never opened the door of the upper walkway, no way leads back to the gates until the next drought. She is not trapped: the whole hall is open to her.
- **Why:** criterion 1.6 forbids a door that opens from the hall, and what the water does in stage 4 is decided in Phase 4. Until then F1 brings the drought.
- **Alternatives:** the door also opens from the hall once she has been on the platform of the sluice hall; the hall end of zone 5 can be entered from the hall.
- **Cost to change:** Medium.
- **Where:** open question 4 in [Design.md](../../specification/Design.md#open-questions).
- **Departs from the documents:** no.

## Code review

First round: the `code-review` skill at level `high` and three reviewing agents (design and player experience, architecture and rules, tests) on the whole phase, from the base commit. Before it, tests that walk through the whole level had found the first three problems. Every finding was checked before it was acted on.

| Finding | Where | Outcome |
| --- | --- | --- |
| In a surge a swimmer could take hold of the stairs through the closed deck of the lowest tier | `player/player.gd` | Fixed, with tests |
| Whoever was before the brickwork when a surge stood could not get past the water wheel on the surface | `level/hall_layout.json`, `models/hall_props.glb` | Fixed: the wheel stands 0.7 m further from the wall (D27) |
| After falling past rungs into the water with a key held, she could not take hold of them until the key was released | `player/player.gd` | Fixed, with a test |
| While a surge falls, a quay ladder led into the boards of the tier that was still lifted | `level/blocks/rungs.gd`, `level/lowest_tier.gd` | Fixed: the ladders shut and open together with the lids, with tests |
| The lowest tier started at rest when the level was loaded while the water fell from a surge | `level/lowest_tier.gd` | Fixed, with a test |
| The height at which the tier comes down, her width and the steepest slope were numbers in the code | `data/balance.tres` | Fixed (D31) |
| The water searched the whole level for lamps every time the camera had moved a metre | `level/water_surface.gd` | Fixed: it searches once |
| `tools/bake_navigation.sh` reported a failure after a door was renamed, although the bake had worked | `tools/navigation/bake.gd` | Fixed |
| The prompt at the shut door showed a key that does nothing; two prompts of the gates could be misread | `level/blocks/interactable.gd`, `zone_6_sluice.tscn` | Fixed (D30) |
| Hall holds references to Ferry and LowestTier, and the debug keys call the player | `level/hall.gd`, `level/debug_keys.gd` | Left: written down in Architecture.md as two exceptions to principle 2 |
| Architecture.md did not name the signal `opened`, the door, the node groups and some rules of the navigation, and had three wrong sentences about light, mist and links | `specification/Architecture.md` | Fixed |
| Design.md had old statements about the bend in the tunnel, the place of the dam, the zero of the heights, the boat, and what a surge closes | `specification/Design.md` | Fixed, own changes marked *(proposed)* |
| The heights in the sluice hall do not fit the text of the choice | D10 | Left: open question 3 in Design.md, for Phase 4 |
| Whoever leaves the sluice hall through zone 5 cannot get back to the gates without a drought | D32 | Left: open question 4 in Design.md, for Phase 4 |
| Wrong facts in this file: D7, D18, D20, D21, D25 | here | Fixed |
| From the boat in a surge she can step onto the outer edge of the lifted tier, outside its rail | `level/hall_ground.gd` | Left: she cannot get behind the rail, so the tier stays closed |
| No test pressed the keys in the scene that the app starts | `tests/test_game_keys.gd` | Fixed |
| A baked file with the mesh of another water state would not have been noticed | `tests/test_level_exits.gd` | Fixed |
| Numbers copied from the balance file into the code would not have been noticed | `tests/test_balance.gd` | Fixed: every field must be read by the code or be listed for a later phase |
| Not tested: the way out of the lifted tier, zone 5 closed at the working level, the door that stays open, E at the door from the hall | `tests/test_level_water_states.gd` | Fixed |
| Only the floors of the zones were measured, not the room between the walls | `tests/test_level_loop.gd` | Fixed |
| "From any point in zone 5" was tested from 13 points | `tests/test_level_escape.gd` | Fixed: also from every metre of the floor, by the length of the way |
| The test of the zone keys accepted 6 of 7 zones, and running as slow as walking was hardly noticed | `tests/test_debug_keys.gd`, `tests/test_player_walk.gd` | Fixed |

Second round: one reviewing agent on the fixes of the first round.

| Finding | Where | Outcome |
| --- | --- | --- |
| When a surge falls, the lowest tier came down on a player who stood on a stall or a crate, and the keys that walk did nothing until she crouched | `player/player.gd` | Fixed: she crouches by herself, with a test at four places |
| The test "under the deck" began with the player standing where there is only room to crouch | `tests/test_level_no_traps.gd` | Fixed: she crouches in and comes up beside the deck |
| D32 said that zone 5 lets her back into the hall in a surge too | here | Fixed: only at the working level |
| Architecture.md did not say that LowestTier shuts the quay ladders | `specification/Architecture.md` | Fixed |
| The rays around her feet had a radius that did not follow `body_radius_m` | `player/body_probe.gd` | Fixed |

The tests were tried with 70 deliberate faults. All that broke a criterion are noticed now, except that the mouse is captured: without a window Godot cannot tell. This was checked in a window.

