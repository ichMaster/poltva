# Poltva

Poltva is a first-person game set in the storm drains under Lviv. It is 2091, and 63 years have passed since a nuclear war destroyed the cities. The first level, Dry Ford, is a brick hall where about two hundred people live above a canal. The water rises and falls, and at night a bell rings that nobody admits to ringing. Myroslava, who is afraid of deep water, finds out who rings it and decides whether the people learn the truth. The level takes about 25 to 40 minutes, has two endings and can be finished without a single fight.

The game speaks Ukrainian: voices, subtitles and menus. It runs on Macs with Apple Silicon and macOS 14 or later. There is also a build for 64-bit Windows 10 or later, which nobody has tried on a PC yet.

![The hall of Dry Ford](menu/backdrop.jpg)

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

To give the game to somebody else, `tools/make_installers.sh` makes `build/installers/Poltva-1.0.0-mac.dmg` and `build/installers/Poltva-1.0.0-windows-setup.exe`. The second needs NSIS (`brew install makensis`); `--mac` or `--windows` makes only one of them.

For checking the level, the argument `--debug-keys` adds keys for the water, the zones and the bell. The game shows the list of them:

```
open build/Poltva.app --args --debug-keys
godot --path . -- --debug-keys
```

The design documents are in [specification](specification/), the rules for changing the code in [CLAUDE.md](CLAUDE.md).

## Opening the app on another Mac

The build has a valid signature, but it is not notarised by Apple. The Mac that built it opens it at once. To pass it on, use the disk image from `tools/make_installers.sh`. On the other Mac, macOS refuses at first:

1. Open the app once and close the message.
2. Open System Settings, Privacy & Security, and scroll down to Security. For about an hour there is a button "Open Anyway" beside the name of the app.
3. Click it and confirm with the password. From then on the app opens like any other.

On macOS 14 it is enough to click the app with the right button, choose Open and confirm. Allow this only for a copy from somebody you trust.

## Installing it on Windows

1. Start `Poltva-1.0.0-windows-setup.exe`. The installer has no signature of a known publisher, so Windows may say that it protected your PC. Click "More info", then "Run anyway", and only if the file comes from somebody you trust.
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

## Licence

The repository has no licence file. Unless it says otherwise, all rights are reserved to the author. The licences of Godot and its parts can be read in the credits of the game.
