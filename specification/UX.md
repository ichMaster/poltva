# Poltva: Player experience

Dec 24, 2026

This document describes Dry Ford from the player's side: what they should feel at each point, how the game tells them what they need to know, and how they control it. The content itself (zones, story, numbers) is in [Design.md](Design.md).

Items marked *(proposed)* are new in these documents and await approval. Everything else comes from the original [level specification](concept/Poltva%20Dry%20Ford%20level%20specification.md) or was approved after it. Where they differ, this document wins.

## Experience goals

1. A new player finishes the level in 25–40 minutes without outside help.
2. The player learns by looking and listening, not by reading instructions *(proposed)*.
3. The player always knows what the water is doing and has time to react to it: a transition takes 40 seconds.
4. The player can finish the level without killing anyone, and the game never forces a fight.
5. The player sees the station react to what they do *(proposed)*.

## Emotional arc

| Stage | Minutes | What the player should feel | What carries it |
| --- | --- | --- | --- |
| Introduction | 2 | Knowing where and when this is | Quiet pictures and Myroslava's voice |
| 1. Entrance | 3 | Curiosity and unease | Darkness, a distant bell, then the first yellow light, the guard's question and the task he gives |
| 2. Station | 8 | Being a stranger among people | The crowd, rumours, trade, the bell ringing by itself |
| 3. Drought | 4 | Tension | The hall falls silent and whispers, station lamps dim, the canal bed opens, the player relies mostly on their own lamp |
| 4. Sluice | 12 | Discovery | The search through dark rooms, Ostap's hut and the truth about the dam |
| 5. Great surge | 4 | Urgency, then a hard choice | Rising water, light that flares and fails, the bell cable and the old rusty wheel |

## Arrival as the tutorial

A new game opens with an introduction of about 87 seconds. Over six quiet pictures Myroslava tells of the war that destroyed the cities, why people live underground and who she is. The name of the place is not among them: the guard says it at the entrance. Neither the bell nor what lives in the river is mentioned: she hears the bell first in the tunnel, and says only «Вже третю ніч б'є». She thinks aloud, sad and quiet, in short plain sentences and without strong feelings, with a pause of about a second between her thoughts. It gives the context and no task, and it does not show the wide view of the hall, which the player is to see first with her own eyes. E or Esc held for a second skips it. A saved game goes on without it. It begins in the dark after the loading screen, with the caption «Львів, 2091», and ends in the tunnel, where the bell, the clocks and the key hints begin. Any key shows how to skip it. If the window loses the focus, the game stops and the introduction goes on afterwards.

Zone 1 teaches movement, light and listening, and the guard footbridge tests attention.

- Myroslava follows the sound of the bell, which grows louder as she approaches, so the player learns to move toward sound.
- The water marks on the tunnel wall hold the answer to the guard's question, so a player who looked around passes. They are in a shaft at the side of the tunnel, and today's mark is orange.
- The light in the tunnel is weak and grey-blue, so the guard's lantern is the first yellow light that is not her own.
- A wrong answer does not end the game: the guard sends Myroslava back to look at the wall.
- After the right answer the guard says what she is to do: find out who rings the bell at night and why, and ask Teofila by the bell first, then Hnat. So the player enters the hall with a task and two names. Whoever has forgotten them can ask him again.
- The tunnel is dark enough that the lamp is needed. Only where she starts, once halfway and in the shaft with the marks a little evening light falls in from the street. The key hint for the lamp appears once, after a few seconds in the darkness behind the first of these places. A second one shows the key of the crank when the light first gets weak.
- The lamp starts with a partial charge, so it runs low in the tunnel and the player learns to crank it before the first danger.

## Information without a HUD

The game keeps on-screen interface to a minimum and tells the player things through the world.

| What the player needs to know | How the game shows it |
| --- | --- |
| Water state and a coming change | The sound of the water, station lamps brightening or dimming, residents turning to look at the water, residents at the rails whispering that it leaves, rumours, the water marks on the walls |
| Lamp charge | The lamp's light dims and flickers as the charge runs out |
| Whether the harpoon gun is loaded | The harpoon is visible on the gun, and up to three spare ones are on its side |
| What can be done with a harpoon that has been shot | The prompts «Витягти гарпун» and «Підняти гарпун»; where several lie together it names the number, «Узяти 2 гарпуни» |
| That a load can be brought down | Its lantern, its slow swing and the creak of the rope |
| Harpoons left | A small count appears for two seconds when it changes and when the gun comes out |
| A wet harpoon gun | Water drips from the gun, and a misfire makes a wet click |
| Matches and rags | A short line at the edge of the screen for two seconds when the number changes. After the first rag it also names its key, E, for six seconds. After the first map it says «M – скласти» as long as she holds it, and then «M – мапа» for six seconds. With two maps the note names what the key does next, «M – мапа Юрчика» and then «M – скласти», as long as she looks at one. While a map is open the note stands below its legend. A free map shows no number of matches |
| Which ways are open and what stands where | The map, for the water state in which she got it |
| What a sign of the station means, only in the English game | A short text on a dark plate above the middle of the view, while she stands before a sign that lies in the light and looks at it |
| Damage taken | The screen edge darkens after a hit and clears slowly |
| Air under water | Sound becomes muffled, the view narrows, Myroslava's breathing becomes strained |
| Where the harpoon will fly | Straight along the middle of the view; there is no crosshair |
| What an enemy is doing | Whiskers rise before a blow and circles spread on the water; a guard raises his arm. A blow falls 0.7 seconds after that |
| The player's own noise | Footsteps sound different on boards, brick and water |
| Where to go next | The bell, light and what people say, a resident who sends her to Hnat if she has not found him, and in the old waterworks the mark «НА СУХИЙ БРІД» with an arrow and two rusty Polish plates that point to the wheel of the old sluice; no objective markers |
| A setting changed with a key | A small display in the upper right corner for two seconds: name, bar and per cent or state, and the keys for it |
| Which keys there are | In a new game the line «Tab – клавіші» in the lower left corner until the list has been opened, for one minute at most |
| That a line can be skipped | «E – далі» below the subtitle for the first 3.5 seconds of each conversation |

## Controls

| Action | Key |
| --- | --- |
| Move and look | WASD and mouse |
| Run, crouch | Shift, C |
| Interact, skip a line of a conversation | E |
| Lamp, crank | F, hold R |
| Shoot, wrench strike | Left button, right button |
| Holster weapon | Q |
| Unfold the map | M |
| Choose an answer | 1, 2, 3 |
| Show or hide the list of keys | Tab |
| Volume down, up | - and = |
| Sound off and on | N |
| Music down, up | [ and ] |
| Voices down, up | ; and ' |
| Brightness down, up | 9 and 0 |
| Mouse slower, faster | , and . |
| Subtitles, captions for sounds | T, Y |
| Full screen or window | U |

All keys can be remapped in the settings. A key that is taken already swaps places with the new one. Esc, F1 to F4 and the mouse wheel cannot be chosen.

- The keys for settings work while the game goes on, also in the introduction and the final shots, but not in the menus. One press changes a value by 10 %, and a held key goes on. N silences everything and brings back the volume from before. Louder and quieter also turn the sound on. The game never starts silent because of N.
- Tab shows all keys at the left side while the game goes on, with the names they have at that moment. The list does not open in the introduction and the final shots.
- If a settings file from before these keys has given one of them to another action, that action keeps it, and the new one gets a free key.
- A short press of C keeps Myroslava crouched until the next one; a longer press crouches only while the key is held.
- She takes hold of rungs by walking against them or stepping off the edge above them, and climbs out of the water by swimming against a low edge. Neither needs a key. E lets go of the rungs.
- With a wet harpoon gun in her hands and nothing within reach that E would use, it wipes it dry with an oiled rag, if she has one.
- A map unfolds by itself as soon as she has got it, whichever it is. It covers about nine tenths of the height of the view while the game goes on. M puts it away, or takes out the other one first if she has two: folded, Sych's, Yurchyk's, folded. Drawing a weapon puts it away, and unfolding it puts the gun away. She holds it with both hands, so E does nothing until it is folded, except that it goes on in a conversation.
- Esc opens the pause menu. It also opens when the window loses the focus. During the introduction and the final shots Esc belongs to them, and only a lost focus stops the game. The game holds the mouse while it is played and gives it back in every menu.
- Started with `--debug-keys`, the app has keys for checking the level: F1, F2 and F3 for the drought, the working level and the surge, the same with Shift for a change without the 40 seconds, Shift with 1 to 7 for the zones, which are then also the place to return to after a failure (from 3 on the guard's question counts as answered), B for the bell, F4 for the crack of the dam, H for the text about all this.

## Interaction and conversation

- E talks, trades and picks up. The thin brickwork has no prompt and does not answer to E: it falls under blows of the wrench, as in a fight. At the wheel of the old sluice it is held for about 3 seconds.
- A short prompt appears next to an object within reach: the key and what it does, in the chosen language. Where a key would do nothing, as at the shut door from the hall, only the text appears.
- Conversations play in the world without pausing the game, and the player can walk away.
- **Skipping.** Whoever has heard a conversation before need not wait for it. A press of E ends the line that sounds, and the next one begins; as long as E stays down, one line after the other ends, up to a question or to the end of the talk. A skipped line counts as said: the player knows what it tells, and the story goes on. This holds for every conversation with a named character, so for the guard, Hnat and Ostap too, and for what Hnat says at both ends of the level. Calls, shouts of the story, rumours, what she says to herself and what the guard says to a drawn weapon cannot be skipped. If something with E in its prompt is in reach, E uses that. A small line «E – далі» below the subtitle names the key for the first seconds of each conversation.
- Nobody talks or trades while she holds a weapon. Beside a named character, the board and the crate with the maps a text without a key asks her to put it away; at Yurchyk's board it is «Сховайте зброю, щоб узяти мапу». The guard of the footbridge says it himself.
- One character speaks first: Sych calls her from a dark corner behind the footbridge, twice at most. No lamp lights him, so she finds him by his voice and with her own lamp. Five matches at the beginning let her buy a map from him at once and learn how trade works.
- Where an answer is required, as at the guard's question, a few short options appear. There are no dialogue trees: the player's story decisions are actions, such as pulling the bell cable or opening the old sluice.

## How the station reacts

- The player walks round people and not through them. In an alarm they pass through her, so that nobody can be kept in the water.
- When the player draws a weapon, people fall silent and back away. Holstering it with Q lets them return to their routine.
- In the station weapons do not fire. Myroslava keeps the weapon lowered when the player presses fire there, so the rule reads as her choice.
- When the bell rings, everyone looks at the water.
- During an alarm residents climb to the upper tiers and help those who fall behind.

## Voice and subtitles

- The game has two languages, Ukrainian and English. The choice holds for everything at once: voices, subtitles, captions, prompts, menus, the maps, the introduction and the ending. There are no English subtitles over Ukrainian voices.
- In the English game the same eleven voices speak English. Those with the long conversations, Myroslava, Hnat, Ostap, Teofila and the guard of the footbridge, have no accent in any line. Yurchyk, Sych and the residents have a Ukrainian accent that is easy to understand. So that nobody takes it for a fault, a sentence on the loading screen of a new game and in the credits says that it is intended, only in the English game.
- Inscriptions of the station stay Ukrainian or Polish in both languages, because they are a part of the place. In the English game the screen shows the meaning of the important ones when the player looks at them from near. Myroslava's song stays Ukrainian, without a translation.
- A voice comes from where the character stands and echoes more in the hall than in the narrow passages.
- While the bell rings, residents fall silent and resume their line afterwards.
- Two story lines never play at once.
- What Myroslava says to herself has the smaller and dimmer subtitle of a rumour. It never delays a conversation, which breaks it off.
- Subtitles are on by default and can be turned off in the settings. If a recording does not exist yet, the subtitle appears on its own.
- A subtitle starts with the speaker's name. Ostap is a stranger there until he has said who he is.
- Important sounds, such as the bell, rising water or a feeler nearby, can be shown as captions for players who cannot hear them. Sound is a mechanic here, so this is an accessibility requirement. They are off until the player turns them on in the settings or with Y. At most three stand at the top of the screen, with the direction if the sound has one, and they follow the text size. They tell only what can be heard at that moment, so a guard who stands still has none. There are none in the introduction and in the final shots.

## Music

- Quiet music accompanies the whole level, the main menu, the endings and the credits. On the level it changes with the water.
- It covers the bell, the water and the feelers no more than needed, because the player finds the way and the danger by ear: it is quieter than voices and effects, and goes down while somebody speaks, while the bell rings and while an enemy hunts nearby. There is no music of danger.
- It has a volume of its own in the settings.

## Moving past feelers

- Ostap's bell rings at a fixed interval in stages 3 and 4. The player hears the rhythm before meeting the first feeler and can time a move to it.
- Pools and dry ground look and sound different, so the player can see where feelers live. The lamp lights the water of a pool.
- She has to wade through their water. The first feeler announces itself: the water goes quiet, a ring spreads, and whiskers appear. Then it shows itself for up to 4 seconds before it hunts her, unless she makes a noise or comes nearer. The island and the lamp beyond it show the way.
- On dry ground close to a pool she is not safe for long: one feeler at a time crawls after her, 8 metres at most. Its wet trail shows how far it has come.
- Captions say when a feeler leaps out of the water, when it crawls and when a great number of them can be heard.
- Whoever keeps still makes no noise, and crouched steps are heard at 1.5 metres only, in water in which she can stand at 4 metres.

## Failure and checkpoints

- After three hits or 20 seconds under water the player returns to the last checkpoint.
- Each checkpoint restores all hits. There is no other healing.
- Checkpoints sit at the boundaries of the five story stages and at two places on the way to Ostap, before the water of the settling chamber and behind it. There the player goes on after a failure. Stage 5 begins again on the gangway before Ostap's door, beside the dam; after the choice it is the landing of the stairs for whoever rang the bell and the beginning of the long tunnel for whoever opened the sluice. The game saves at each one, after Hnat's offer, when the game is paused or closed between the offer and the drought, and after the whispers about the water.
- On failure the screen fades out and back in at the checkpoint, with no menu in between.
- A corrupted save does not stop the game: it offers to restart the level.

## The choice and the ending

- The player rings the bell to tell the truth, or silently opens the old sluice. There is time for only one.
- Before the dam cracks, Ostap says in a few words what can be done: the bell wakes the people, and somebody will be saved; the old sluice comes to his mind only afterwards and with doubt, because nobody has opened it for a hundred years, and he does not know whether it works and takes all the water. With his last words he opens the door to the gangway and sends her out to look at the dam. That there is time for only one of the two, and where the wheel is, he shouts when the dam breaks. So the player chooses knowingly, but not with certainty.
- Both ways begin on the gangway before his hut: the bell over the gangway, by the stairs; the sluice back through the hut and up behind the tank, where the lantern at its wheel is seen from the top of the steps. No marker is shown on the screen for either.
- The wheel to turn is told by its look and by his words: the old one is large and rusty and stands alone on a balcony above the sluice, the red one is jammed.
- No clock counts the 54 seconds. Ostap shouts once that the dam has broken and what the two ways are, and if she runs past him to the sluice, he calls after her to hurry and where the wheel is. Then Myroslava repeats to herself, while she runs, what the two ways out are, and twice where the handle and the wheel are. At every new try he shouts again.
- Both are physical actions with no confirmation dialog.
- After the bell the way leads up the stairs and along the upper walkway, and beside it the player sees the water rush up. Behind the door Hnat stands with his lantern: a few steps, and she stops before him. He tells in five short sentences what has become of the people, of Ostap and of Stari Mlyny. The water is seen close below the boards on which they stand. Nobody else can be asked, and nothing has to be looked for: with his last word the level ends.
- After the silence Ostap is heard calling for help, with subtitles, from the side where his hut was. The player may go to him, finds the water there, and has to turn back to the long tunnel. No text says that nobody can save him.
- The way over the upper walkway has fallen in after the silence. The player hears it at the wheel, with a caption for the sound, and whoever swims to the stairs finds the heap at their end. No text says where to go instead: the painted mark «НА СУХИЙ БРІД» does.
- She drops into dark water at the end of the long tunnel. One bright point and one voice lead her: Hnat's lantern and his call from the side of the water marks. Nothing can hurt her there, no text tells where to swim, and whoever does not find him is brought to him after a while. He pulls her out, says where the water has gone, asks what has happened, and gets no answer. Why she kept silent she tells over the final shots.
- Over the final shots Myroslava tells with subtitles how it has ended, in four lines after the truth and in ten after the silence. After the truth they show the flooded hall, the arch through which the water runs on to Stari Mlyny, and the wall with the children's marks and a new line far above the old ones. After the silence they show the hall, the place of Ostap, Hnat, and the wall. The place of Ostap is the dark water where his hut stood, with its boards and his hat.
- The final shots take about 45 seconds after the truth and about 75 after the silence: each lasts as long as her words. E or Esc held for a second goes on to the credits from the first moment.
- Credits follow the final shot, then the main menu. They name the author and what the game was made with. The song «Тихо, Полтво» begins with them. Opened from the main menu, they let the song go on where it is.

## Menus and settings

- **Main menu:** Continue, New game, Settings, Credits, Quit, and a button that changes the language, named in the other one. The game starts in Ukrainian on every computer, so in a new installation this button says «English». At the right stands the poster: Myroslava from behind, who looks back over her shoulder, before the hall with its moving water. The title «Полтва» is as large as on a poster. Her song «Тихо, Полтво» is sung there; whoever stays longer hears a piece without words after it. Continue tells the stage and the minutes played, and New game asks first if a saved game would be lost.
- **Pause menu (Esc):** Continue, Restart from checkpoint, Settings, Quit to the main menu. All keys stand beside the entries.
- **Controls:** key remapping, mouse sensitivity, invert Y, hold or toggle for run and crouch.
- **Quick keys:** the keys that change settings during the game, each can be remapped.
- **Audio:** sound on or off, master, voice, music and effects volume. While the sound is off, a note says so.
- **Subtitles:** the language of texts and voices together, which counts at once and which «Reset all» keeps; on or off, captions for sounds on or off, text size 100, 125 or 150 % («Звичайний», «Більший», «Найбільший»). A line that no longer fits in two rows comes in parts.
- **Display:** fullscreen or windowed (on Windows the game starts in fullscreen, because a window of 1920 × 1080 does not fit the usual screen there), brightness, head bob on or off.

This version is played with keyboard and mouse only, without a gamepad. Myroslava keeps no journal: whoever has forgotten something can ask people again.

## Open questions

None at the moment.
