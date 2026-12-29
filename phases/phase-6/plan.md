# Phase 6 plan: English adaptation

The contracts are in the commit "Phase 6 contracts": the texts of the screen in `texts/uk.po` and `texts/en.po` with the same keys, `Settings.language` and `Settings.LANGUAGES`, `Lines.Line.texts`, `audios`, `text` and `audio`, `Talks.Answer.texts`, the fields `text_en` and `audio_en` in `data/lines.json`, `text_en` of the answers in `data/talks.json`, and `--english`. Names, words and manners of speech are in [glossary.md](glossary.md).

How a text gets to the screen: a scene or a constant holds the key, such as `MENU_CONTINUE`. A `Label` or `Button` whose whole text is a key translates it by itself. Whoever puts a text together calls `tr()`, or `TranslationServer.translate()` in a static function, and does it again on `Settings.changed`.

| Package | Files | Criteria | Needs | Status |
| --- | --- | --- | --- | --- |
| A. Settings | `autoload/settings.gd`, `menu/settings_menu.*`, `menu/quick_settings.*`, `menu/key_list.gd` and their tests | 6.3, choice in the settings | contracts | merged |
| B. Menus | `menu/main_menu.*`, `pause_menu.*`, `menu_question.*`, `loading.*`, `credits.*` and their tests | 6.3, choice in the main menu, restart, saved games; the message about the accent | contracts | merged |
| C. Prompts | `actors/characters/`, prompts of `level/`, `player/player_reach.gd`, `player_purse.gd`, `player_lamp.gd`, `harpoon.gd` and their tests | 6.2, prompts and notes | contracts | merged |
| D. Captions and signs | `level/captions.gd`, new `level/signs/` and their tests | 6.2, captions; the meaning of the signs | contracts | merged |
| E. Speech in the game | `autoload/voice_player.gd`, `level/intro/`, `level/ending/`, `tests/test_lines.gd` and the tests of these | 6.5, the comparison with the recordings; scenes as long as the English words | contracts, for its last run G | merged |
| F. Maps | `player/player_map*.gd` and their tests | 6.2 and 6.4 for the maps | contracts | merged |
| G. Voices | `tools/voices/`, `tools/make_voices.sh`, `audio/voice/en/` | 6.5, the recordings | contracts, for recording T1 and T2 | merged, all 358 lines recorded |
| H. Installers and READMEs | `tools/installer/`, `tools/make_installers.sh`, `README.md`, version 1.1.0 | the release | contracts | merged |
| I. Checks of the whole | new `tests/test_texts.gd`, `tests/test_english.gd`, `tests/test_first_release.gd`, a tool for the pictures of 6.4 | 6.1, 6.2, 6.4, 6.6 | contracts, for its last run all | merged |
| T1. Conversations | `text_en` of the 192 lines of the kind `talk` | 6.7 | contracts | merged |
| T2. Everything else that is said | `text_en` of the other 166 lines | 6.7 | contracts | merged |
| J. Editor | `text_en`, `spoken_en`, `texts/en.po` | 6.7 as far as it can be checked here | T1, T2 | merged |

After the editor come the recordings, then the checks. `python3 tools/voices/side_by_side.py` writes `lines.md`, all texts in both languages, for the owner.
