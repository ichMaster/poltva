# Poltva: Vision

Dec 24, 2026

This document says what Poltva is and what every decision about it should serve. The other documents build on it:

- [Design.md](Design.md): the level, its characters, story and mechanics.
- [UX.md](UX.md): what the player sees, hears and does from minute to minute.
- [Architecture.md](Architecture.md): how the game is built in Godot.
- [Roadmap.md](Roadmap.md): the order of work and the definition of done.

Items marked *(proposed)* are new in these documents and await approval. Everything else comes from the original [level specification](concept/Poltva%20Dry%20Ford%20level%20specification.md) or was approved after it. Where they differ, this document wins.

## The game

Poltva is an original first-person 3D shooter set in the storm drains beneath Lviv. It takes its name from the river that runs under the city in a covered channel.

The first level, Dry Ford, is one inhabited underground settlement and 25–40 minutes of play. The player is Myroslava, a young storm-drain walker, haughty, sarcastic and quick with her tongue, who is afraid of deep water. She arrives at the settlement, is given the task to find out who rings the bell at night and why the water has changed, and decides whether the community learns the truth.

## The place

Dry Ford is the brick hall of an old storm drain where about two hundred people live above a canal. The water in the canal rises and falls, and the settlement depends on it: a water wheel powers the lamps, residents winch the lowest tier of decking up when the water rises, and they farm fish in cages in the canal.

The year is 2091. In 2028 a nuclear war began in Ukraine and destroyed the cities. Nobody remembers any more why it began or who began it: those who remembered died of radiation long ago. In Lviv people went down into the old tunnel of the river Poltva, because there is still water there, and began to live simply, as they once had in the city. There has been no light above for 63 years, but down here the water turns a wheel and the wheel gives light. Who else has survived on the surface is unknown, because nobody has gone up there for many years. Now there are rumours of a new threat that lives in the river.

Two communities read the water differently. The Counters record the surges and believe the water has a language of its own. The Masons want to wall up the canal for good.

One image holds the place together: on one wall children mark their height beside the water marks, and the highest water mark is above every child's.

## The story in one sentence

The bell rings at night because Ostap, the sluice keeper recorded as "taken by the water", is warning that the dam the Masons built will soon give way, and the player decides whether the settlement hears that warning or whether she trusts an old sluice that nobody has opened for a hundred years.

## Pillars

Every feature serves at least one of these, and none works against them.

1. **Water rules everything.** Water controls routes, light, sound and combat. Its three states open and close parts of the level, and set the brightness of the lamps. Moving through water is the loudest thing the player can do, and a dunking makes the harpoon gun unreliable.
2. **The station is alive.** Thirty residents work, eat, trade and sleep on a schedule. They fall silent when the player draws a weapon, look at the water when the bell rings and help each other climb during an alarm.
3. **Attention beats firepower.** The first test is reading a water mark off a tunnel wall. Feelers hunt by sound and guards by light. Every fight can be avoided, and the level can be finished without a single kill.
4. **Choices cost something.** Ringing the bell wakes the people, so that they can save themselves, but the lowest tier is lost. Opening the old sluice is a gamble: nobody knows whether it takes all the water. It does, this time, and the tier stands; but nobody has been warned, so not everybody gets away, and Ostap dies. The consequences are visible in the hall.
5. **Mood comes from light and sound.** A dripping vault, creaking boards, voices that echo in the hall and close in around the player in the passages, and a lamp that runs down. The palette is dark brick, rust, greenish water and yellow light. The look is realistic, and everything in it is generated: models by Blender scripts, surfaces by shaders. No third-party textures or models are used.

## Tone

Close quarters and a visible hierarchy: debtors live at the bottom, those with power at the top, and curtains of sailcloth let every quarrel through. Poverty is real, since people pay with dry matches in sealed tubes, but so is solidarity. The dread is quiet and comes from the water more than from the creatures in it.

## Scope of this version

| Item | Amount |
| --- | --- |
| Levels | 1 (Dry Ford) |
| Play time | 25–40 minutes |
| Zones | 7 |
| Named characters | 6 |
| Residents | 30 |
| Enemies | 14: 11 feelers, 3 Mason guards |
| Endings | 2 |
| Platform | macOS on Apple Silicon; an installer for 64-bit Windows, whose frame rate nobody has measured |
| Voice-over | Every line, in Ukrainian and in English; the English has a Ukrainian accent, except in the monologues at the beginning and at the end |

## Non-goals

- No fluid simulation: the water is a plane whose height the game sets.
- No platform other than Mac and Windows in this version.
- Combat is not the main source of challenge, and killing is never required.
- Single-player only *(proposed)*.
- One handcrafted level, no procedural content *(proposed)*.

## Decisions made

- All lines are voiced.
- This version is made for the Mac: all measurements and checks are done there. Since December 28, 2026 there is also a build for Windows.
- Engine: Godot 4 with GDScript. Models: Blender scripts. Development: Claude Code with Opus 5.6.
