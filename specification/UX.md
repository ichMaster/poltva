# Poltva: Player experience

Dec 24, 2026

This document describes Dry Ford from the player's side: what they should feel at each point, how the game tells them what they need to know, and how they control it. The content itself (zones, story, numbers) is in [Design.md](Design.md).

Items marked *(proposed)* are new in these documents and await approval. Everything else comes from the original [level specification](concept/Poltva%20Dry%20Ford%20level%20specification.md) or was approved after it. Where they differ, this document wins.

## Experience goals

1. A new player finishes the level in 15–20 minutes without outside help.
2. The player learns by looking and listening, not by reading instructions *(proposed)*.
3. The player always knows what the water is doing and has time to react to it: a transition takes 40 seconds.
4. The player can finish the level without killing anyone, and the game never forces a fight.
5. The player sees the station react to what they do *(proposed)*.

## Emotional arc

| Stage | Minutes | What the player should feel *(proposed)* | What carries it |
| --- | --- | --- | --- |
| 1. Entrance | 2 | Curiosity and unease | Darkness, a distant bell, then the first yellow light and the guard's question |
| 2. Station | 5 | Being a stranger among people | The crowd, rumours, trade, the bell ringing by itself |
| 3. Drought | 4 | Tension | Station lamps dim, the canal bed opens, the player relies on their own lamp |
| 4. Sluice | 4 | Discovery | Ostap's hideout and the truth about the dam |
| 5. Great surge | 3 | Urgency, then a hard choice | Rising water, light that flares and fails, the bell cable and the gates |

## Arrival as the tutorial

Zone 1 teaches movement, light and listening, and the guard footbridge tests attention.

- Myroslava follows the sound of the bell, which grows louder as she approaches, so the player learns to move toward sound.
- The water marks on the tunnel wall hold the answer to the guard's question, so a player who looked around passes. They are in a shaft at the side of the tunnel, and today's mark is orange *(proposed)*.
- The light in the tunnel is weak and grey-blue, so the guard's lantern is the first yellow light that is not her own *(proposed)*.
- A wrong answer does not end the game: the guard sends Myroslava back to look at the wall *(proposed)*.
- The tunnel is dark enough that the lamp is needed. The key hint for the lamp appears once, after a few seconds in darkness *(proposed)*. A second one shows the key of the crank when the light first gets weak *(proposed)*.
- The lamp starts with a partial charge, so it runs low in the tunnel and the player learns to crank it before the first danger *(proposed)*.

## Information without a HUD *(proposed)*

The game keeps on-screen interface to a minimum and tells the player things through the world.

| What the player needs to know | How the game shows it |
| --- | --- |
| Water state and a coming change | The sound of the water, station lamps brightening or dimming, residents turning to look at the water, rumours, the water marks on the walls |
| Lamp charge | The lamp's light dims and flickers as the charge runs out |
| Whether the harpoon gun is loaded | The harpoon is visible on the gun |
| Harpoons left | A small count appears for two seconds when it changes and when the gun comes out |
| A wet harpoon gun | Water drips from the gun, and a misfire makes a wet click |
| Matches and rags | A short line at the edge of the screen for two seconds when the number changes. After the first map and the first rag it also names the key, M or E, for six seconds *(proposed)* |
| Which ways are open | Yurchyk's map, for the water state in which it was bought *(proposed)* |
| Damage taken | The screen edge darkens after a hit and clears slowly |
| Air under water | Sound becomes muffled, the view narrows, Myroslava's breathing becomes strained |
| Where the harpoon will fly | Straight along the middle of the view; there is no crosshair *(proposed)* |
| What an enemy is doing | Whiskers rise before a blow and circles spread on the water; a guard raises his arm. A blow falls 0.7 seconds after that *(proposed)* |
| The player's own noise | Footsteps sound different on boards, brick and water |
| Where to go next | The bell, light and what people say; no objective markers |

## Controls

| Action | Key |
| --- | --- |
| Move and look | WASD and mouse |
| Run, crouch | Shift, C |
| Interact | E |
| Lamp, crank | F, hold R |
| Shoot, wrench strike | Left button, right button |
| Holster weapon | Q |
| Unfold the map | M |
| Choose an answer | 1, 2, 3 |

All keys can be remapped in the settings. A key that is taken already swaps places with the new one. Esc, F1 to F4 and the mouse wheel cannot be chosen *(proposed)*.

- A short press of C keeps Myroslava crouched until the next one; a longer press crouches only while the key is held *(proposed)*.
- She takes hold of rungs by walking against them or stepping off the edge above them, and climbs out of the water by swimming against a low edge. Neither needs a key. E lets go of the rungs *(proposed)*.
- With a wet harpoon gun in her hands and nothing within reach that E would use, it wipes it dry with an oiled rag, if she has one *(proposed)*.
- The map covers the lower two thirds of the view while the game goes on. M or drawing a weapon puts it away, and unfolding it puts the gun away. She holds it with both hands, so E does nothing until it is folded *(proposed)*.
- Esc opens the pause menu. It also opens when the window loses the focus *(proposed)*. The game holds the mouse while it is played and gives it back in every menu.
- Until Phase 5 every build has keys for checking the level: F1, F2 and F3 for the drought, the working level and the surge, the same with Shift for a change without the 40 seconds, Shift with 1 to 7 for the zones, which are then also the place to return to after a failure (from 3 on the guard's question counts as answered), B for the bell, F4 for the crack of the dam, H for the text about all this *(proposed)*.

## Interaction and conversation *(proposed)*

- E talks, trades, picks up and works the gates; at a gate it uses the wrench without a separate step.
- A short prompt appears next to an object within reach: the key and what it does, in Ukrainian. Where a key would do nothing, as at the shut door from the hall, only the text appears *(proposed)*.
- Conversations play in the world without pausing the game, and the player can walk away.
- Nobody talks or trades while she holds a weapon. Beside a named character and the board with the maps a text without a key asks her to put it away, and the guard of the footbridge says so himself *(proposed)*.
- Where an answer is required, as at the guard's question, a few short options appear. There are no dialogue trees: the player's story decisions are actions, such as pulling the bell cable or closing the gates.

## How the station reacts

- The player walks round people and not through them. In an alarm they pass through her, so that nobody can be kept in the water *(proposed)*.
- When the player draws a weapon, people fall silent and back away. Holstering it with Q lets them return to their routine *(proposed)*.
- In the station weapons do not fire. Myroslava keeps the weapon lowered when the player presses fire there, so the rule reads as her choice *(proposed)*.
- When the bell rings, everyone looks at the water.
- During an alarm residents climb to the upper tiers and help those who fall behind.

## Voice and subtitles

- Every line is voiced in Ukrainian.
- A voice comes from where the character stands and echoes more in the hall than in the narrow passages.
- While the bell rings, residents fall silent and resume their line afterwards.
- Two story lines never play at once.
- Subtitles are on by default and can be turned off in the settings. If a recording does not exist yet, the subtitle appears on its own.
- A subtitle starts with the speaker's name. Ostap is a stranger there until he has said who he is *(proposed)*.
- Important sounds, such as the bell, rising water or a feeler nearby, can be shown as captions for players who cannot hear them. Sound is a mechanic here, so this is an accessibility requirement *(proposed)*.

## Moving past feelers

- Ostap's bell rings at a fixed interval in stages 3 and 4. The player hears the rhythm before meeting the first feeler and can time a move to it.
- Pools and dry ground look and sound different, so the player can see where feelers can reach. The lamp lights the water of a pool *(proposed)*.
- Whoever keeps still makes no noise, and crouched steps are heard at 1.5 metres only *(proposed)*.

## Failure and checkpoints

- After three hits or 20 seconds under water the player returns to the last checkpoint.
- Each checkpoint restores all hits. There is no other healing.
- Checkpoints sit at the boundaries of the five story stages, and the game saves at each one.
- On failure the screen fades out and back in at the checkpoint, with no menu in between *(proposed)*.
- A corrupted save does not stop the game: it offers to restart the level.

## The choice and the ending

- The player rings the bell to tell the truth, or silently closes the gates. There is time for only one.
- Before the dam cracks, Ostap says plainly that one excludes the other and what each will cost, so the player chooses knowingly *(proposed)*.
- No clock counts the 40 seconds. Ostap shouts twice how little time is left and where the handle and the wheels are, and at every new try he says first what it is about *(proposed)*.
- Both are physical actions with no confirmation dialog *(proposed)*.
- The consequences of the choice are visible in the hall. Every named character there can be asked how it ended *(proposed)*.
- The final shot shows the wall with the children's marks and a new water line on it.
- The final shot takes about half a minute. E or Esc held for a second goes on to the credits *(proposed)*.
- Credits follow the final shot, then the main menu *(proposed)*.

## Menus and settings

- **Main menu:** Continue, New game, Settings, Credits *(proposed)*, Quit. Continue tells the stage and the minutes played, and New game asks first if a saved game would be lost *(proposed)*.
- **Pause menu (Esc):** Resume, Restart from checkpoint, Settings, Quit to main menu.
- **Controls:** key remapping, mouse sensitivity, invert Y, hold or toggle for run and crouch.
- **Audio:** master, voice and effects volume.
- **Subtitles:** on or off, text size 100, 125 or 150 %. A line that no longer fits in two rows comes in parts *(proposed)*. Sound captions follow in Phase 5.
- **Display:** fullscreen or windowed, brightness, head bob on or off.

This version is played with keyboard and mouse only, without a gamepad. Myroslava keeps no journal: whoever has forgotten something can ask people again.

## Open questions

1. Language of the interface and subtitles: Ukrainian only, or Ukrainian voice with English subtitles as well. Phase 3 has Ukrainian only *(proposed)*.
2. Music: the specification names none. Is the soundtrack only ambient sound and voices?
