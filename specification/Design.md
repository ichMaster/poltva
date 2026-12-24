# Poltva: Dry Ford level design

Dec 24, 2026

This document describes the level: the place, its zones, the people in it, the story and the mechanics. How the player perceives and controls all this is in [UX.md](UX.md). How it is built is in [Architecture.md](Architecture.md). Why it exists is in [Vision.md](Vision.md).

Items marked *(proposed)* are new in these documents and await approval. Everything else comes from the original [level specification](../concept/Poltva%20Dry%20Ford%20level%20specification.md).

## The station

Dry Ford is the brick hall of an old storm drain beneath Lviv, where about two hundred people live above a canal.

**Arrival.** First a bell carries out of the darkness, then comes the smell of soap and smoke, and around the bend the first yellow light appears. On the footbridge a guard stops the heroine and asks for today's water mark. A stranger would not know it, so the answer has to be read off the tunnel wall.

**The hall.** A 14-metre vault rests on brick dark with damp. The canal runs down the middle, and three tiers of wooden decking hang above it on chains. When the water rises, residents winch the lowest tier up.

**Close quarters.** Homes are divided by curtains of sailcloth and old raincoats, so silhouettes show through and every quarrel is heard. Debtors live at the bottom and those with power at the top. Laundry dries on ropes, boards creak underfoot, and the vault never stops dripping.

**Economy.** People farm fish in cages, grow watercress under lamps and boil soap. They pay with dry matches in sealed tubes.

**Light.** A water wheel powers the lamps. They burn bright at high water and barely glow in a drought, when the settlement sinks into darkness.

**Two communities.** The Counters record the surges and believe the water has a language of its own. The Masons want to wall up the canal for good.

**Landmark.** On one wall children mark their height beside the water marks. The highest water mark is above every child's.

## Level layout

The seven zones form a loop: the player leaves the hall by the lower route and returns to it through the sluice.

| Zone | Size, m | What is here | What it does for the player |
| --- | --- | --- | --- |
| 1. Entrance tunnel | 60 × 4 | Darkness, water marks on the wall | Teaches movement, light and listening |
| 2. Guard footbridge | 10 × 6 | Gate, guard, lantern | First conversation and a test of attention |
| 3. Main hall | 45 × 18 | Canal, three tiers, market | Trade, rumours, quests |
| 4. Bell room | 6 × 6 | Bell, surge ledger | Start of the investigation |
| 5. Walled-up passage | 50 × 3 | Fresh brickwork, tracks, fish cages | Stealth and the first fight |
| 6. Sluice hall | 25 × 20 | Three gates, the keeper's hideout | Water control, main fight |
| 7. Upper walkway | 40 × 2 | Narrow ledge above the canal | The way back during the surge |

The route through the zones:

```
1 Entrance tunnel → 2 Guard footbridge → 3 Main hall ↔ 4 Bell room
3 Main hall → canal bed (drought only) → 5 Walled-up passage → 6 Sluice hall
6 Sluice hall → 7 Upper walkway → 3 Main hall
```

## Water states

The water has three states, and each one changes the available routes. The state changes with the story and through the gates in zone 6. A transition between states takes 40 seconds, so the player has time to react.

| State | Level relative to the footbridge | Open | Closed | Light |
| --- | --- | --- | --- | --- |
| Drought | −1.5 m | Canal bed, entrance to zone 5 | Boat | Barely glowing |
| Working | 0 m | Market, boat, all tiers | Canal bed | Normal |
| Surge | +2.5 m | Upper walkway | Footbridge, lowest tier | Bright, then fails |

## Characters

| Character | Who they are | What they want | What they hide |
| --- | --- | --- | --- |
| Myroslava | The heroine, a storm-drain walker | To find the source of the strange surges | She fears deep water |
| Teofila | Old bell-ringer, a Counter | To preserve the surge ledger | She is going deaf and carries food behind the wall |
| Hnat Tseholka | Head of the Masons | To wall up the canal | He knows the wall will not hold |
| Yurchyk | A boy who sells maps | To earn a place higher up | Half his maps are out of date |
| Ostap | The sluice keeper | To warn people | He is alive, though recorded as "taken by the water" |

## Residents

Besides the five named characters, the level has 30 residents.

- **Schedule.** Residents work, eat, trade and sleep, and a full cycle lasts 8 minutes.
- **Reactions.** When the player draws a weapon, people fall silent and back away. When the bell rings, everyone looks at the water. During an alarm they climb to the upper tiers and help those who fall behind.
- **Rumours.** There are 20 short lines that depend on the water level and on what the player has already learned.

## Story and walkthrough

The player finds out who rings the bell at night and decides whether the community will learn of it.

| Stage | Minutes | Water | What happens |
| --- | --- | --- | --- |
| 1. Entrance | 2 | Working | Myroslava follows the sound of the bell, finds the water mark and gets past the guard. |
| 2. Station | 5 | Working | She trades, listens to rumours and sees the bell ring by itself. Teofila asks her not to look for the cause, while Hnat offers payment for the answer. |
| 3. Drought | 4 | Drought | The water recedes, the lamps dim and the canal bed is exposed. Behind the fish cages the player finds fresh brickwork and a passage. |
| 4. Sluice | 4 | Drought *(proposed)* | Ostap lives behind the wall. He pulls the bell cable because the pressure is growing and the wall will soon fall. Hnat walled up the passage to hide this. |
| 5. Great surge | 3 | Surge | The wall cracks. The player switches the gates and returns to the hall by the upper walkway. |

The stages add up to 18 minutes. Checkpoints sit at the boundaries of the five stages.

### The choice

Before the finale the player can ring the bell and tell the truth, or silently close the gates. Both actions happen in the sluice hall, where the bell cable that Ostap pulls and the three gates are *(proposed)*.

| Ending | What happens | What the hall shows afterwards *(proposed)* |
| --- | --- | --- |
| Truth | People manage to climb up, but the lowest tier is lost and the community removes Hnat. | The lowest tier's chains hang empty, and its residents crowd the middle tier. |
| Silence | The tier survives, but Ostap is left behind the water and Hnat keeps his power. | The hall looks as before. Teofila no longer carries food behind the wall. |

The final shot shows the wall with the children's marks and a new water line on it.

## Mechanics

Every mechanic rests on water: it controls routes, light, sound and combat.

- **Water.** The state changes with the story and through the gates in zone 6. A transition takes 40 seconds.
- **Light.** The player's lamp holds 4 minutes of charge and can be recharged by hand crank. Cranking is audible at 8 metres. The station's lamps run on the water wheel and follow the water state.
- **Sound.** A footstep is heard at 4 metres, running at 10 and moving through water at 14. The bell drowns out everything for 6 seconds.
- **Damp.** After a dunking the harpoon gun misfires one shot in four until it is dried by a stove.

### Weapons

- **Pneumatic harpoon gun.** Holds one shot and takes 3 seconds to reload. 8 harpoons can be found on the level.
- **Adjustable wrench.** Serves for close combat and opens the gates.

### Enemies

| Enemy | Count | How it finds the player | Weakness |
| --- | --- | --- | --- |
| Feeler, a blind creature with long whiskers | 4 | By sound and ripples | Loses the trail when the bell rings |
| Mason guard | 3 | By light and movement | Retreats once wounded |

Each enemy moves through four behaviour states:

1. **Idle.** Walks its route.
2. **Search.** Goes to the last known position and searches for 12 seconds.
3. **Attack.** Pursues the player until it loses them for 5 seconds.
4. **Retreat.** A guard falls back once wounded, and a feeler swims away from the bell.

### Combat rules

- Every fight can be avoided.
- In the station weapons do not fire; they only change how people behave.

### Failure

The player survives three hits or 20 seconds under water, then returns to the last checkpoint.

### Trade

The station has a market, and the currency is dry matches in sealed tubes. Yurchyk sells maps, and an out-of-date map shows a route that the current water state has closed *(proposed)*. The rest of the goods are not decided yet (see open questions).

## Voice-over content

Every line on the level is voiced in Ukrainian: the conversations of the five named characters and 20 resident rumours. Each of the five characters, Myroslava included, has their own voice, and the rumours are shared among four resident voices.

## Balance values

Every number in this document's mechanics lives in `data/balance.tres`, so balance can change without touching code. This table is the list of that file's fields. The field names are *(proposed)*.

| Field | Value | Meaning |
| --- | --- | --- |
| `water_level_drought_m` | −1.5 | Water height in drought, relative to the footbridge |
| `water_level_working_m` | 0.0 | Water height in the working state |
| `water_level_surge_m` | 2.5 | Water height in the surge |
| `water_transition_s` | 40 | Duration of a transition between states |
| `lamp_charge_s` | 240 | Full lamp charge |
| `crank_recharge_rate` | TBD | Seconds of light gained per second of cranking |
| `crank_noise_radius_m` | 8 | How far cranking is heard |
| `step_noise_radius_m` | 4 | How far a footstep is heard |
| `run_noise_radius_m` | 10 | How far running is heard |
| `wade_noise_radius_m` | 14 | How far moving through water is heard |
| `bell_mask_s` | 6 | How long the bell drowns out all other sound |
| `damp_misfire_chance` | 0.25 | Misfire chance of a wet harpoon gun |
| `harpoon_capacity` | 1 | Shots per load |
| `harpoon_reload_s` | 3 | Reload time |
| `player_max_hits` | 3 | Hits the player survives |
| `air_s` | 20 | Time the player survives under water |
| `enemy_sense_hz` | 10 | Sense checks per second |
| `enemy_search_s` | 12 | Search duration |
| `enemy_lose_s` | 5 | Time out of contact before an attack ends |
| `crowd_cycle_s` | 480 | Length of the residents' daily cycle |

The number of harpoons, feelers and guards is set by placing them in the level scenes, not in `balance.tres` *(proposed)*.

## Open questions

1. What the player buys and sells besides maps, and how they get matches.
2. How many hits each enemy takes, and how much a feeler's and a guard's hit costs the player.
3. How fast the crank recharges the lamp.
4. Whether the guard on the footbridge belongs to the Masons.
