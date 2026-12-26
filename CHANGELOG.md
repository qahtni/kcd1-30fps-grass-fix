# Changelog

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
