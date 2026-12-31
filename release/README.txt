30 FPS GRASS & WATER FIX 1.2.3
High Framerate Water and Grass
Kingdom Come: Deliverance (Steam, 1.9.8)
Author: mrtaxerman

GRASS
The game moves grass in fixed steps of 35 ms, about 28 times a second, and
holds each pose until the next step. So grass looks like 30 fps even when
the game runs at 60, 120 or more. This mod blends smoothly between those
steps every frame (the same method Crysis 3 Remastered uses on the same
engine), so grass moves at your real frame rate. The grass simulation
itself is unchanged: same wind, same bending, same speed.

WATER
The ripples on water are simulated in fixed steps of 25 ms, at most one
step per frame, and the same ripple picture is shown until the next step:
30 steps a second at 60 fps, 40 at most. This mod shows a smooth blend
between the last two steps on every frame, so ripples move at your real
frame rate. The ripple simulation itself is unchanged: same shape, same
speed.

FILES IN THIS ARCHIVE
- install\KCDGrassWater.asi: the fix, one small plugin for grass and water.
  When the game starts it finds the grass and the ripple code in WHGame.dll
  and adds the blend, in memory only. No game file is changed.
- install\version.dll: Ultimate ASI Loader 10.0.2 by ThirteenAG (MIT
  license, install\Ultimate-ASI-Loader-LICENSE.txt). It loads .asi plugins.
- Install-Windows.bat, Uninstall-Windows.bat
- Install-Linux-SteamDeck.sh, Uninstall-Linux-SteamDeck.sh
  Plain text: open them in a text editor to see exactly what they do.

UPDATING FROM 1.1.0 OR 1.0.0
Just run the installer of this version. It removes the old plugins
KCDGrassFix.asi and KCDWater.asi: the new one replaces both. If you install
by hand, delete those two yourself (nothing breaks if you forget: whatever is
done already is not done twice).

INSTALL (WINDOWS)
1. Extract the archive anywhere, for example to Downloads.
2. Double-click Install-Windows.bat in the extracted folder.
It finds Steam, GOG and Epic copies of the game and puts KCDGrassWater.asi
and version.dll next to KingdomCome.exe: Bin\Win64, on Epic
Bin\Win64MasterMasterEpicPGO. If it can't find the game, drag the game folder
onto Install-Windows.bat. Windows needs no launch options.

INSTALL ON STEAM DECK / LINUX
1. Switch to Desktop Mode and extract the archive anywhere, for example to
   Downloads.
2. Exit Steam: right-click the Steam icon in the taskbar > Exit Steam.
3. Right-click an empty spot in the extracted folder > Open Terminal Here,
   type
     bash Install-Linux-SteamDeck.sh
   and press Enter.
It finds the game in every Steam library (SD card included, also Flatpak
Steam), in Heroic and in ~/Games, copies the two files to Bin/Win64 (on Epic
Bin/Win64MasterMasterEpicPGO) and tells Proton to load version.dll from the
game folder. Proton prefers its own built-in version.dll otherwise, and the
fix would not load. It does that in two places:
- the game's launch options in Steam get WINEDLLOVERRIDES="version=n,b" in
  front of what is already there. Steam must be closed for this, because
  Steam rewrites its settings when it exits. If Steam is still running, the
  installer asks you to close it, or you can skip that step;
- the game's Proton prefix gets the same setting (works without closing
  Steam, but only after the game has been started once).
If neither was possible, the installer says so and shows the exact launch
options to type in: right-click the game > Properties > General > Launch
Options. For a game somewhere else, add its folder:
  bash Install-Linux-SteamDeck.sh "/path/to/KingdomComeDeliverance"
A copy that Heroic or Lutris starts does not use Steam's settings: add the
environment variable WINEDLLOVERRIDES with the value version=n,b to the
game's settings there. The installer reminds you.

INSTALL BY HAND (NO SCRIPT)
To open the game folder: in Steam, right-click Kingdom Come: Deliverance >
Manage > Browse local files.
1. Copy install\KCDGrassWater.asi and install\version.dll into Bin\Win64, on
   Epic Bin\Win64MasterMasterEpicPGO (the folder with KingdomCome.exe).
2. Steam Deck / Linux only: set the game's launch options to
     WINEDLLOVERRIDES="version=n,b" %command%
   If there was something in the box already, keep it after %command%,
   for example: WINEDLLOVERRIDES="version=n,b" %command% -devmode

CHECK THAT IT WORKS
After starting the game, Bin\Win64\KCDGrassWater.log says
"grass fix applied" and "ripple fix applied". The grass difference is easiest
to see on short, shaking tufts of grass close to the camera in windy weather;
the water difference on the rings around you while you walk through shallow
water.
At 30 fps and below there is hardly any difference.

TURNING THE WATER PART OFF
Create a text file Bin\Win64\KCDGrassWater.ini with the single line
  mode 0
and the game keeps its own ripple animation. Delete the file to turn the
fix on again. If Native DLSS Support is installed too, also set
SmoothRipples = 0 in its KCDDLSS.ini: it has the water fix built in.

OTHER MODS BY THE SAME AUTHOR
All of them can be installed together, in any order.
- Native DLSS Support contains the grass fix too, and newer versions the
  water fix as well. Only one of the two mods does each job, by itself; the
  log says which. You can keep this mod or remove it.
- CPU Performance Patch (KCDPerf.asi) and Far Contact Shadows: no overlap.
The plugin mods share one version.dll. Each uninstaller removes it only
when no other .asi plugin is left in Bin\Win64.

UNINSTALL
- With the script: in the game folder, double-click
  30FPSGrassWaterFix-Uninstall.bat (Windows), or run
    bash 30FPSGrassWaterFix-Uninstall.sh
  (Steam Deck / Linux, with Steam closed). Uninstall-Windows.bat /
  Uninstall-Linux-SteamDeck.sh in the extracted archive do the same.
- By hand: delete KCDGrassWater.asi, its .log file and version.dll from
  Bin\Win64 (keep version.dll if you use other .asi mods). On Linux also
  remove WINEDLLOVERRIDES="version=n,b" from the launch options.

GOOD TO KNOW
- Made on the Steam version 1.9.8. The plugin has no fixed addresses: it finds
  its places by the pattern of the code around them and reads the offsets it
  needs from there, so GOG, Epic and other versions work as long as the code
  itself is the same. Only Steam 1.9.8 is tested. Where a pattern is not found,
  that fix stays off, the other one still works, and the log says so. If you
  have GOG, Epic or another version: please post your KCDGrassWater.log.
- Works next to other mods; pak mods and the Mods folder are not involved.
  If you already use another ASI loader as version.dll, the installer leaves
  it alone and the fix loads through it.
- Tested on Windows 11 and on Linux with Proton (Bazzite); the grass part
  also on the Steam Deck.
- If the water part meets anything unexpected while the game runs, it
  switches itself off for that session and says so in the log; the
  game then shows its own ripples.

CHANGES
1.2.3
- Mac with CrossOver (D3DMetal): the ripple fix switched itself off there. This
  version has a fix. It worked in a test build; this release itself has not
  been checked on a Mac yet. Nothing changes on Windows and Linux.
- Closed a rare crash at the start of the game next to older plugins that
  change the same place in the game's code at the same moment.
- Installers: a file that is a link into another place (a mod manager's
  folder) is replaced in every case, the other place is not changed.

1.2.2
- Installers: Kingdom Come: Deliverance II is not taken for the game any more.
- Installers: the game is found when its path has a % in it, when its folder
  is a link, and when the archive was extracted into the game folder.
- Linux: for a Heroic or Lutris copy the installer now says what to set there,
  and uninstalling it no longer touches the settings of the Steam copy.
- Linux: waits until Proton has really closed before it changes the prefix;
  no false alarm because of a second Steam account.
- Uninstallers say so when a file could not be deleted.
- KCDGrassWater.ini also works when saved as Unicode or UTF-8 with BOM.
1.2.1
- Fixed: below 40 fps the ripples moved less evenly than without the mod.
  They now move like the game's own there. Above 40 fps nothing changes.
1.2.0
- One plugin, KCDGrassWater.asi, instead of KCDGrassFix.asi and KCDWater.asi.
  The installer removes the old two.
- Other game versions: the patterns that find the code leave more open (stack
  slots, structure offsets), and the offsets are read from your game's code.
- Works next to Native DLSS Support without setting anything aside.
1.1.0
- New: water ripple fix (KCDWater.asi). The mod is now called
  30 FPS Grass & Water Fix.
- The installers work together with Native DLSS Support and the other
  plugin mods (shared version.dll, grass fix not loaded twice).
- The grass plugin is unchanged.
1.0.0
- First release.
