# Poltva

![Myroslava looks back over her shoulder, a harpoon gun in her hand. Beside her stands an old rusty sluice with the name of the game, ПОЛТВА, in cast letters](tools/poster/title.jpg)

> [!IMPORTANT]
> ## 🇺🇦 🇬🇧 The game is in Ukrainian and in English
> From version 1.1.0 on, voices, subtitles and menus are in both languages. Choose yours in the main menu or in the settings. At the first start the game takes the language of the system: Ukrainian if the system is in Ukrainian, otherwise English.
>
> Some of the English voices have a Ukrainian accent on purpose, because the story takes place in Lviv.
>
> **Dry Ford is only the first location of the game. To be continued!**

**A story-driven first-person game about the people who live under Lviv, and about the river that can drown them.**

**Download:** [for Mac](https://github.com/ichMaster/poltva/releases/download/v1.1.0/Poltva-1.1.0-mac.dmg) · [for Windows](https://github.com/ichMaster/poltva/releases/download/v1.1.0/Poltva-1.1.0-windows-setup.exe)

https://github.com/user-attachments/assets/ef47a1d2-f018-4123-9a23-2271f1b6ca34

## The game

Lviv, 2091. A nuclear war destroyed the cities 63 years ago, and nobody remembers any more why it began. In Lviv people went down into the old tunnel of the Poltva, a real river that flows in a tunnel under the city, and stayed there. The water turns a wheel, and the wheel lights the lamps. Nobody goes up to the surface any more. Those who did never came back.

Dry Ford is one of these settlements: a brick hall with wooden decks above a canal, where about two hundred people live, trade and quarrel. They pay with dry matches and mark on the wall how high the water has come. Lately it has behaved strangely, people whisper that something lives in it, and at night a bell rings that nobody admits to ringing.

You play Myroslava, a tunnel walker from another settlement: young, haughty, quick with her tongue, and afraid of deep water. She has to find out who rings the bell and why the water has changed. In the end she has to choose, and the choice has its price.

- **The water decides where you can go.** It falls, rises and floods. Each time some ways open and others close, and the lamps burn brighter or go out.
- **The hall is alive.** Thirty residents work, eat, trade and sleep. They look at the water when the bell rings and fall silent when you draw a weapon.
- **Listening helps more than shooting.** You carry a lamp that has to be cranked, a harpoon gun and a wrench. What hunts in the tunnels goes by sound or by light, so every fight can be avoided.
- **Two endings**, and you see in the hall what your choice has done.

Dry Ford is the first location of Poltva, and more will follow. It is meant to take 25 to 40 minutes. It runs on Macs with Apple Silicon and macOS 14 or later. There is also a build for 64-bit Windows 10 or later.

![The hall of Dry Ford](menu/backdrop.jpg)

## Download

A click on the name of the file downloads it. Both are also on the page of the [latest release](https://github.com/ichMaster/poltva/releases/latest), at the bottom under "Assets".

| System | File | Needs |
| --- | --- | --- |
| Mac | [Poltva-1.1.0-mac.dmg](https://github.com/ichMaster/poltva/releases/download/v1.1.0/Poltva-1.1.0-mac.dmg) | Apple Silicon (M1 or later), macOS 14 or later |
| Windows | [Poltva-1.1.0-windows-setup.exe](https://github.com/ichMaster/poltva/releases/download/v1.1.0/Poltva-1.1.0-windows-setup.exe) | 64-bit Windows 10 or later, a graphics card with Vulkan |

Neither file is signed by an author whom Apple or Microsoft has checked, so both systems warn before the first start. What to do then: [on a Mac](#opening-the-app-on-another-mac), [on Windows](#installing-it-on-windows).

## How to play

| Action | Key |
| --- | --- |
| Move and look | WASD and mouse |
| Run, crouch | Shift, C |
| Talk, take, use | E |
| Lamp, crank it | F, hold R |
| Shoot, strike with the wrench | Left button, right button |
| Put the weapon away | Q |
| Unfold the map, once you have one | M |
| Choose an answer | 1, 2, 3 |
| Pause | Esc |
| List of all keys, also those for sound and picture | Tab |

All keys except Esc can be changed in the settings. Listen: water, bell and voices tell more than the screen does.

## Building it

You need macOS on Apple Silicon, [Godot 4.7](https://godotengine.org) as `godot` on the path, and its export templates. Xcode is not needed, only its command line tools.

```
godot --path .          # play from the project; the first time run "godot --path . --import" before it
tools/build.sh --without-music   # build/Poltva.app; the music is not in this repository, see below
tools/test.sh           # all tests, without a window; only the one of the music does not pass without it
tools/test.sh menus     # one file, tests/test_menus.gd
```

To give the game to somebody else, `tools/make_installers.sh` makes `build/installers/Poltva-1.1.0-mac.dmg` and `build/installers/Poltva-1.1.0-windows-setup.exe`. The second needs NSIS (`brew install makensis`); `--mac` or `--windows` makes only one of them.

For checking the level, the argument `--debug-keys` adds keys for the water, the zones and the bell. The game shows the list of them, in Ukrainian:

```
open build/Poltva.app --args --debug-keys
godot --path . -- --debug-keys
```

The design documents are in [specification](specification/), the rules for changing the code in [CLAUDE.md](CLAUDE.md).

## Opening the app on another Mac

The build has a valid signature, but it is not notarised by Apple. The Mac that built it opens it at once. To pass it on, use the disk image: open it and drag Poltva onto the folder Applications. On the other Mac, macOS refuses at first:

1. Open the app once and close the message.
2. Open System Settings, Privacy & Security, and scroll down to Security. For about an hour there is a button "Open Anyway" beside the name of the app.
3. Click it and confirm with the password. From then on the app opens like any other.

On macOS 14 it is enough to click the app with the right button, choose Open and confirm. Allow this only for a copy from somebody you trust.

## Installing it on Windows

1. Start `Poltva-1.1.0-windows-setup.exe`. The installer has no signature of a known publisher, so Windows may say that it protected your PC. Click "More info", then "Run anyway", and only if the file comes from somebody you trust.
2. Follow the installer. It needs no administrator and puts the game into `%LOCALAPPDATA%\Programs\Poltva`.
3. Start Poltva from the Start menu. The game needs a graphics card with a driver for Vulkan.

The game is removed in the settings of Windows, under the installed apps. The saved games and settings stay in `%APPDATA%\Godot\app_userdata\Poltva`.

## How it was made

- The engine is Godot, with the Mobile renderer and GDScript.
- The models are built by Python scripts in Blender ([tools/blender](tools/blender/)). The surfaces of brick, wood, iron and water are computed by shaders and scripts.
- The sounds are computed by scripts ([tools/sounds](tools/sounds/)).
- The voices and the music were made with ElevenLabs on a paid plan. No actor was recorded. The recordings of the music are not in this repository ([why](audio/music/README.md)); without them the game runs without music. The song of the main menu was made with Suno on a paid plan, and the picture beside it, from which the icon is cut as well, with OpenAI's image generator.
- The tests use GUT, which is included in `addons/gut` with its own licence.

There are no models, textures or sounds from third parties.

### In numbers

Version 1.0.0, in Ukrainian, was made with Claude Code and Claude Opus 5.6 from December 24 to 28, 2026. The numbers are those of that version, without the English one.

| | |
| --- | --- |
| Claude Code time | About 65 hours by the clock, with up to several agents at work at once |
| Human time | About 30 hours, 6 to 7 hours a day |
| Tokens | About 3.7 billion: 30 million written by the model, 160 million of new context, the rest context read again from the cache |

The time of Claude Code is the sum of Phases 0 to 5 in the [Roadmap](specification/Roadmap.md#status), without the pauses in which the work waited for the owner. The human time is the owner's own estimate. The tokens come from the logs of Claude Code, without ElevenLabs, Suno and the image generator.

## Licence

The repository has no licence file. Unless it says otherwise, all rights are reserved to the author. The licences of Godot and its parts can be read in the credits of the game.
