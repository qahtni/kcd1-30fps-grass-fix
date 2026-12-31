# Changelog

## 1.2.3 (2026-12-31)

- Mac with CrossOver and D3DMetal: the ripple fix switched itself off there, because Windows calls report D3DMetal's memory as free. It asks in another way now. Seen working on a Mac with a test build that has the same fix; this release itself has not been checked on a Mac yet. Nothing changes on Windows and Linux.
- Next to older plugins: a plugin that locks a page of the game's code again after its own change could crash the game at the start, when this plugin was writing to the same page at that moment. The write is repeated now. 1.2.2 had closed only the other half (this plugin locking a page under another one).
- Installers: the uninstaller in the game folder and the loader's licence file, when they were links into another place, were written through into that place. They are replaced now, as the plugin and the loader were in 1.2.2 already.
- Windows installer: a `version.dll` that is a link to a file that no longer exists was taken for another loader and left alone, so the fix did not load. It is replaced now.

## 1.2.2 (2026-12-30)

The fixes for grass and water themselves are unchanged. All of this came out of a review of the whole code.

- Windows installer and uninstaller: folders with a `%` in the path work, for the game (dragged, Steam, GOG, Epic) and for the extracted archive ("damaged" before). An archive extracted into the game folder is recognised. Read-only files are replaced and deleted. The uninstaller stops with an error when `version.dll` could not be deleted.
- Linux installer and uninstaller, copies that Steam does not start (Heroic, Lutris): the installer wrote the setting into Steam and said "Done", but the fix did not load; it now says what to set in Heroic or Lutris. Uninstalling such a copy removed the settings that the Steam copy's plugins need; it leaves Steam alone now.
- Linux: the check for a Proton that is still closing never matched (Proton writes its folder with a slash at the end), and the waits did not wait. The setting could be lost when the installer ran right after the game.
- Windows: a dragged folder that is not the game gives an error; before, another copy of the game that was found through Steam, GOG or Epic was changed in its place.
- All installers: Kingdom Come: Deliverance II is no longer taken for the game (GOG, Epic and Heroic installs next to each other). A comma in an Epic path and other letters in a Heroic path (`\u00fc`) work.
- Linux: a game folder, `Bin` or `Win64` that is a link works; the uninstaller no longer overlooks other plugins behind such a link.
- Linux launch options: a second Steam account that never started a game no longer causes "not added"; a grouped setting like `version,dinput8=n,b` is accepted; with a different setting the installer shows a complete line to type in; unusual quoting is left alone instead of being damaged.
- `KCDGrassWater.ini` is read in every form Notepad and PowerShell save it in (UTF-8 with BOM, both kinds of UTF-16), and `Mode 0` or a tab work too. When Native DLSS Support does the ripples, the log says how to turn them off.
- A `KCDGrassWater.cmd` that cannot be deleted is no longer run five times a second, and one that is still being written is no longer lost.
- Uninstallers: the loader stays when another plugin lies in a folder below `scripts`, `plugins` or `update`. Windows: Steam is also found when the installer runs as another administrator.
- Linux launch options: options without `%command%`, two `WINEDLLOVERRIDES` and a damaged letter in Steam's file are handled; an old account that cannot be set no longer makes the result "not added".
- The patched memory pages stay writable: two mods that patch the same page at the same moment could have crashed the game (found by reading, never seen).
- The uninstaller in the game folder works on that folder only. When the game was gone from there, it could go on to another copy.
- Linux: with two Steam copies of the game, uninstalling one leaves the Steam settings for the other, also when that one is on a drive (SD card) that is not connected. Plugin folders are found in any case (`Scripts`).
- Linux launch options: a `WINEDLLOVERRIDES` inside quotes is left alone (it could break the line), and so are options with several commands (`cd ... && ... %command%`), where the setting would go to the wrong command; the installer shows the whole line to enter. When another setting for `version.dll` wins, the installer says that the fix will not load, and it no longer suggests a line that drops your other options.
- Installers: a plugin file that is a link into another place no longer changes that place, and a different `version.dll` of the same size is left alone on Windows.
- Water: every address read from the game's code is checked before it is used, so an unknown game version cannot crash there. When another plugin hooks the same place at the same moment, its hook stays.
- Built with `-fno-strict-aliasing`, so the compiler cannot reorder reads of the game's memory (no wrong value was seen), and with unwind information, so crash reports show the right callers.
- Source: the common work of a plugin (log, files, memory, code search) is separate from the grass and water code now (`src/kcd_*.h`, `src/grass.h`). Nothing changes in the game.
- Tests: the new grass code is run natively by `src/test_all.sh`, four more altered copies of the game DLL, the settings file in all its forms, 48 more Linux installer tests, and the first tests of the Windows installers.

## 1.2.1 (2026-12-26)

- Fixed: below 40 fps the water part made the ripples less even than the game itself (at 30 fps two big moves, then a small one). The blend now never moves on by more than one ripple step per frame: below 40 fps the ripples move as evenly as without the mod, and around 40 fps there is no jump between the two. Above 40 fps nothing changes. The grass part is unchanged.

## 1.2.0 (2026-12-26)

- One plugin instead of two: `KCDGrassWater.asi` replaces `KCDGrassFix.asi` and `KCDWater.asi`. The installers remove the old two and keep a `KCDWater.ini` as `KCDGrassWater.ini`. Old plugins that are still in the folder do no harm: nothing is patched twice.
- Other game versions (GOG, Epic, other builds): the byte patterns now leave open what may differ between builds, not only addresses but also stack slots, structure offsets and the engine's vtable slots, and the plugin reads the offsets it needs from the matched code. Checked offline with altered copies of the Steam DLL; only Steam 1.9.8 is tested in the game.
- Each fix stands alone: if one pattern is not found, the other fix still works.
- Next to Native DLSS Support nothing is set aside any more. Newer versions of it contain the water fix too; the plugin that loads first does the ripples.
- Removed: the test command `gun`, the only part with fixed addresses.

## 1.1.0 (2026-11-11)

- New: water ripple fix (`KCDWater.asi`). Ripples on water move at the real frame rate instead of 30 to 40 steps a second. The mod is now called 30 FPS Grass & Water Fix.
- The installers work together with Native DLSS Support (which contains the grass fix: the grass plugin is then stored as `KCDGrassFix.asi.off`) and with the other plugin mods (shared `version.dll`).
- The grass plugin is unchanged (same file as 1.0.0).
- 2026-12-25, archive updated: the installers find GOG and Epic copies too (Epic: `Bin\Win64MasterMasterEpicPGO`; on Linux also through Heroic). The mod itself is unchanged and not tested on GOG or Epic.

## 1.0.0 (2026-11-05)

- First release.
