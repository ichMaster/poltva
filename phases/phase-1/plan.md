# Phase 1 plan: grey box

Read this together with the Phase 1 section of [Roadmap.md](../../specification/Roadmap.md), [Design.md](../../specification/Design.md), [UX.md](../../specification/UX.md) and [Architecture.md](../../specification/Architecture.md).

## Coordinates of the level

All zones share one coordinate system, the one of `level/hall_layout.json`: x across the hall, y up, z along the canal, metres, y = 0 is the working water level. Every zone scene stands at the origin and is drawn in these coordinates. The route leads toward −z: the player starts at z = 95.

Water levels: drought −1.5, working 0, surge +2.5. One water plane covers the whole level, so every floor below the water height is under water. Floors that must stay dry in a surge are at y ≥ 3.0.

| Zone | Outline x | Outline z | Floor y | Ceiling y |
| --- | --- | --- | --- | --- |
| 1 Entrance tunnel, 60 × 4 | −2 … 2 | 36.5 … 96.5 | 3.1 from z 96.5 to 92.5, then an even slope down to 0.3 at z 36.5 | 3 m above the floor |
| 2 Guard footbridge, 10 × 6 | −3 … 3 | 26.5 … 36.5 | bed −1.45; deck 0.3 at x −1.2 … 1.2 | 4.0 |
| 3 Main hall, 45 × 18 | −9 … 9 | −22.5 … 22.5 | quays 0.3; bed −1.45 at x −3 … 3; tiers 2.4, 5.6, 8.8 | vault |
| 4 Bell room, 6 × 6 | −0.3 … 5.7 | 23.5 … 29.5 | 5.6 | 9.6 |
| 5 Walled-up passage, 50 × 3 | −1.5 … 1.5 | −76.5 … −26.5 | −1.45 | 1.6 |
| 6 Sluice hall, 25 × 20 | −10 … 10 | −101.5 … −76.5 | channel −1.45 at x −3 … 3, with a pool down to −2.6 at z −87.6 … −82; far bank 0.3 at x −10 … −3; platform 3.0 at x 3 … 10 | 8.0 |
| 7 Upper walkway, 40 × 2 | 1.7 … 3.7 | −64.5 … −24.5 | 5.6 | 8.2 |

The hall of Phase 0 has a tunnel stub at both ends: the canal, 5.2 m wide, under an arch with its apex at y 2.9, from z ±22.5 to ±26.5. The stubs belong to the hall.

### Where zones meet

| Connection | Where | Details | Scene that holds it |
| --- | --- | --- | --- |
| Outside – 1 | z 96.5 | A closed grate at the upper end. `ExitTo0` stands in front of it, on the dry landing | 1 |
| 1 – 2 | z 36.5, y 0.3 | Open over the full width of the tunnel, at least 2.4 m high. The floor of zone 1 meets the deck of zone 2 | 1 |
| 2 – 3 | z 26.5 … 22.3, y 0.3 | The deck of the footbridge, x −1.2 … 1.2, with rails goes on through the stub to the end bridge of the hall (z 20.5 … 22.3, y 0.3) | 2, `Connections` |
| 2 gate | z 29.0 | A wall across the whole chamber, from the bed to the ceiling, with one opening: x −0.7 … 0.7, y 0.3 … 2.3. The gate stands open. A grate closes the canal under the deck. In a surge the opening is entirely under water, so the footbridge is closed | 2 |
| 3 – 4 | hall end wall z 22.5, x 2.1 … 3.3, y 5.6 … 7.7 | From the landing of the middle tier (z 21 … 22.5) through a threshold z 22.5 … 23.5 into the room. Always open | opening: hall model; landing: hall; threshold: 4 |
| 3 – 5 | z −26.5 … −26.75 | Fresh brickwork over the whole stub (x ±2.8, y −1.5 … 3.2) with one gap: x −0.45 … 0.45, y −1.45 … −0.35. Crawl through crouched. At the working level the gap is under water | 5 |
| 5 way out at the hall end | rungs on the wall x −1.5 at z −28.0, from −1.45 to 3.1 | Shaft through the ceiling at x −1.5 … −0.5, z −28.5 … −27.5. Floor 3.1 at x −8.0 … −1.5, z −28.9 … −27.1, then a corridor x −8.0 … −6.8 to the opening in the hall's end wall at z −22.5 (x −8.0 … −6.8, y 3.1 … 5.1). From there one can only drop to the quay, or into the water of a surge. Nobody can climb up there from the hall | opening: hall model; the rest: 5 |
| 5 – 6 | z −76.5 | The passage opens over its full width and height into the channel | 5 / 6 |
| 6 rungs | wall x 3.0 at z −77.6 and z −88.0, from −1.45 to 3.0; wall x −3.0 at z −80.0, from −1.45 to 0.3 | The first ones are the way out of zone 5 at the sluice end | 6 |
| 6 – 7 | doorway in the wall z −76.5 at x 3.3 … 4.9, y 3.0 … 5.6 | Ramp x 3.3 … 4.9 from z −76.9 (y 3.0) to z −72.2 (y 5.6), landing y 5.6 at x 1.7 … 4.9, z −72.2 … −64.5, always open | 6, `Connections` |
| 7 – 3 | z −24.5 … −22.5, x 2.1 … 3.3, y 5.6 … 7.7 | Threshold with a door at z −23.0 that opens only from the walkway side and then stays open; from the hall side one steps onto the landing of the middle tier (z −21 … −22.5) | opening: hall model; landing: hall; door and threshold: 7 |

Beside the ledge of zone 7, at x 3.7 … 6.7, an open shaft goes down to a channel with its bed at −1.45. A rail keeps the player on the ledge.

### Ways inside the hall

- From the quay to the lowest tier: the quay ladders. From tier to tier: the steep stairs. Both are climbed like rungs.
- From the quay straight to the middle tier: two upright ladders (`long_ladders` in the layout file) at the ends of the left gallery. In a surge they are the way out of the water.
- Between the sides: the bridges at z ±11 of every tier, the end bridge, and the ferry.
- When a surge starts, the lowest tier rises by `lowest_tier_lift_m` within `lowest_tier_lift_s`. Quay ladders end below it then. Lids close the openings of the middle tier over the three stairs from the lowest tier; people who climb from below pass them, from above they are a floor. So the lowest tier is closed, and whoever is on it can leave. When the water has fallen enough, the tier comes down again and the lids open.
- The ferry: at the working level the player boards at a jetty and presses E on board; the boat crosses to the other jetty within `ferry_crossing_s`. If the boat is on the other side, E at the jetty calls it. In a drought it lies on the bed and does not move; in a surge it does not carry, but one can climb into it from the water.

## Contracts

The code of the contracts is in the repository: read `level/blocks/*.gd`, `level/zones/zone.gd`, `level/level_navigation.gd`, `player/player.gd`, `data/balance.gd`, `level/hall_layout.json`.

- **Block** (`level/blocks/block.gd`): every solid thing of the grey box. Its position is the middle of the box. `form = RAMP` rises along −z; turn the node around y for other directions. `HIDDEN` for solids that a model already shows. Walkable slopes are at most 40°.
- **Rungs**, **RouteLink**, **Interactable** in the same folder. Rungs make their RouteLink themselves. Every other way that a navigation mesh cannot show (gap, door, drop, lid) needs a RouteLink.
- **Zone** (`level/zones/zone.gd`): root of every zone scene, with the children Floor, Walls, Props, Lights, Connections, Markers. The merged outline of the blocks below `Floor` is the size of the zone; floors of connections go below `Connections`.
- **Physics layers:** 1 ground (all blocks), 2 moving ground (boat, lowest tier), 3 player, 4 interactables, 5 rungs. The player's mask is 1 and 2.
- **Water:** only through WaterSystem. `water_state_changed` arrives at the start of a transition. If `WaterSystem.is_moving()` is false at that moment, the water was put there at once: take the final position at once too.
- **Moving parts of the hall models:** all meshes that rise with the lowest tier lie below an empty node `LowestTier` in `hall_tiers.glb` and in `hall_props.glb` (`common.gather_under`, called after `split_for_lamps`). Chains, rods, sheaves, stairs, quay ladders and everything of other tiers stay outside it.
- **Lights of the grey box:** plain `OmniLight3D` without shadow, range up to 9 m, energy up to 1.2, warm yellow, no group. A few per zone, no more than 6 near one block. They stay lit in every water state.
- **Prompts** (`Interactable.prompt`) are short and in Ukrainian.
- **Numbers** of the game come from `data/balance.tres`. Sizes of geometry live in the scenes and in `hall_layout.json`.
- Untyped declarations are errors. Comments and names in English, plain words, as in the existing code. Tabs in GDScript.

## Packages

| Package | Owns | Criteria and items | Status |
| --- | --- | --- | --- |
| contracts | `project.godot`, `data/`, `level/blocks/`, `level/zones/zone.gd`, scenes as stubs | – | Done |
| player | `player/`, `tests/test_player_*.gd` | 1.8 (movement) | Merged |
| walker | `tests/scripted_walker.gd`, `tests/test_scripted_walker.gd`; after the merge `tests/test_level_*.gd` | 1.1, 1.2, 1.4, 1.5 | Merged |
| zones-1-2 | `level/zones/zone_1_tunnel.tscn`, `zone_2_footbridge.tscn`, `tests/test_zones_1_2.gd` | zone scenes | Merged |
| zones-4-7 | `level/zones/zone_4_bell_room.tscn`, `zone_7_walkway.tscn`, `level/one_way_door.*`, `tests/test_zones_4_7.gd` | 1.6 | Merged |
| zone-5 | `level/zones/zone_5_passage.tscn`, `tests/test_zone_5.gd` | gap, rungs, pools | Merged |
| zone-6 | `level/zones/zone_6_sluice.tscn`, `level/gate_control.*`, `tests/test_zone_6.gd` | gates, stairs | Merged |
| hall-shell | `tools/blender/hall_structure.py`, `models/hall_structure.glb`, `tests/test_hall_structure.gd` | openings | Merged |
| hall-tiers | `tools/blender/hall_tiers.py`, `models/hall_tiers.glb`, `tests/test_hall_tiers.gd` | landings, long ladders, `LowestTier` | Merged |
| hall-homes | `tools/blender/hall_props.py`, `tools/blender/props/homes.py` and helpers, `models/hall_props.glb`, homes part of `tests/test_hall_props.gd` | lower homes, `LowestTier` | Merged |
| hall-canal | `tools/blender/props/canal.py`, `models/hall_props.glb`, boat part of `tests/test_hall_props.gd` | second jetty, boat | Merged |
| hall-body | `level/zones/zone_3_hall.tscn`, `tests/test_hall_body.gd` | solid ground of the hall | Merged |
| hall-moving | `level/hall.gd`, `level/hall.tscn`, `level/ferry.*`, `level/lowest_tier.*`, `actors/walking_crowd.gd`, `tests/test_hall.gd`, `test_ferry.gd`, `test_lowest_tier.gd` | boat, lowest tier | Merged |
| navigation | `level/level_navigation.*`, `level/navigation/`, `tools/bake_navigation.sh`, `tools/navigation/`, `tests/test_navigation.gd` | 1.3, 1.7 | Merged |
| tools | `level/start.*`, `level/game.tscn`, `level/probe.tscn`, `level/debug_keys.gd`, `level/water_surface.*`, `autoload/water_system.gd`, `tools/*.sh`, `tools/probe/`, their tests | 1.8 (debug key), C-1 | Merged |
