#!/usr/bin/env bash
# 30 FPS Grass & Water Fix 1.2.3 - installer for Steam Deck / Linux (Proton).
#   bash Install-Linux-SteamDeck.sh [game folder]
# Run it from the extracted archive, wherever that is (for example Downloads).
# It finds the game itself: in every Steam library (native and Flatpak Steam, SD cards and other
# drives Steam knows about), else in ~/Games (Heroic, Lutris). A game folder given as the first
# argument wins over all of that.
# What it does (nothing else):
#   1. Checks the game is closed.
#   2. Copies install/KCDGrassWater.asi (the fix) and install/version.dll (Ultimate ASI Loader) to
#      Bin/Win64, next to KingdomCome.exe. A different version.dll that is already there is left alone.
#      Removes the two plugins of version 1.1.0, KCDGrassFix.asi (also as .off) and KCDWater.asi: the
#      new one replaces both. A KCDWater.ini is kept as KCDGrassWater.ini.
#   (3. and 4. only for the copy that Steam starts. For a Heroic or Lutris copy it tells you what to set there.)
#   3. Steam/Proton: adds the line "version"="native,builtin" to the game's Proton prefix
#      (DLL overrides in user.reg, backup kept), so Proton loads version.dll from the game folder.
#   4. Steam: puts WINEDLLOVERRIDES="version=n,b" in front of the game's launch options (the same
#      setting, kept by Steam even if the prefix is reset). Steam has to be closed for this: it
#      rewrites its settings file when it exits. If Steam is running, the installer asks you to close
#      it, or tells you what to type into the launch options yourself. Backup kept.
#   5. Copies the uninstaller to the game folder as 30FPSGrassWaterFix-Uninstall.sh (and removes
#      30FPSGrassFix-Uninstall.sh of version 1.0.0).
# No game file is changed.
set -u

# Started by double-click (no terminal): reopen in a terminal so the messages stay readable.
if [ ! -t 1 ] && [ -z "${GAF_TERM:-}" ] && { [ -n "${DISPLAY:-}" ] || [ -n "${WAYLAND_DISPLAY:-}" ]; }; then
  command -v konsole >/dev/null && GAF_TERM=1 exec konsole --hold -e bash "$0" "$@"
  command -v xterm >/dev/null && GAF_TERM=1 exec xterm -hold -e bash "$0" "$@"
fi

ASI_SHA=@ASI_SHA@   # install/KCDGrassWater.asi
UAL_SHA=@UAL_SHA@   # install/version.dll
LINE='"version"="native,builtin"'
die() { echo; echo "ERROR: $*"; echo "Nothing more was changed."; exit 1; }
@KCD_COMMON@

SELF=$(cd "$(dirname "$0")" && pwd -P)
echo "30 FPS Grass & Water Fix 1.2.3 - install"
if [ $# -ge 1 ]; then
  is_game "$1" || die "No Kingdom Come: Deliverance in $1 (it is the folder with Bin, Data and Engine)."
  GAME=$(cd "$1" && pwd -P)
else
  mapfile -t found < <(find_game | awk '!seen[$0]++')
  if [ ${#found[@]} -eq 0 ]; then
    die "Kingdom Come: Deliverance not found. Run it with the game folder:
  bash Install-Linux-SteamDeck.sh \"/path/to/KingdomComeDeliverance\""
  elif [ ${#found[@]} -eq 1 ]; then
    GAME=${found[0]}
  else
    echo "Found more than one copy of the game:"; for i in "${!found[@]}"; do echo "  $((i + 1))) ${found[$i]}"; done
    [ -t 0 ] || die "Run it again with the game folder as the first argument."
    read -r -p "Install into which one? Number: " n
    [[ "$n" =~ ^[0-9]+$ ]] && [ "$n" -ge 1 ] && [ "$n" -le ${#found[@]} ] || die "No such number."
    GAME=${found[$((n - 1))]}
  fi
fi
echo "Game folder: $GAME"
B=$(bin_dir "$GAME"); BN=${B#"$GAME"/}
pgrep -f '[K]ingdomCome\.exe' >/dev/null && die "The game is running. Close it first."
[ -f "$SELF/install/KCDGrassWater.asi" ] && [ -f "$SELF/install/version.dll" ] || die "The install folder is missing from $SELF."
[ "$(sha "$SELF/install/KCDGrassWater.asi")" = "$ASI_SHA" ] || die "install/KCDGrassWater.asi is damaged. Download the mod again."
[ "$(sha "$SELF/install/version.dll")" = "$UAL_SHA" ] || die "install/version.dll is damaged. Download the mod again."

# 1. The files next to KingdomCome.exe (--remove-destination: a file that is a link into another copy must not change that copy)
cp --remove-destination "$SELF/install/KCDGrassWater.asi" "$B/KCDGrassWater.asi" || die "Could not copy KCDGrassWater.asi to $B."
rm -f "$B/KCDGrassWater.log"
echo "Plugin: $BN/KCDGrassWater.asi copied."
[ -e "$B/KCDGrassFix.asi" ] || [ -e "$B/KCDGrassFix.asi.off" ] || [ -e "$B/KCDWater.asi" ] &&
  echo "Old version: KCDGrassFix.asi and KCDWater.asi removed, the new plugin replaces both."
[ -e "$B/KCDWater.ini" ] && [ ! -e "$B/KCDGrassWater.ini" ] && mv -f "$B/KCDWater.ini" "$B/KCDGrassWater.ini"
rm -f "$B/KCDGrassFix.asi" "$B/KCDGrassFix.asi.off" "$B/KCDGrassFix.log" "$B/KCDWater.asi" "$B/KCDWater.log" "$B/KCDWater.cmd" ||
  die "Could not remove the plugins of the old version from $B."
[ -e "$B/KCDDLSS.asi" ] && echo "Native DLSS Support is installed and contains the grass fix too, newer versions also the water fix. That is fine: only one of them does it."
if [ -e "$B/version.dll" ] && [ "$(sha "$B/version.dll")" != "$UAL_SHA" ]; then
  echo "Loader: $BN/version.dll is already there and is a different file. Left alone."
  echo "        If it is an ASI loader, the fix loads through it. Check $BN/KCDGrassWater.log after a start."
else
  cp --remove-destination "$SELF/install/version.dll" "$B/version.dll" || die "Could not copy version.dll to $B."
  cp -f --remove-destination "$SELF/install/Ultimate-ASI-Loader-LICENSE.txt" "$B/Ultimate-ASI-Loader-LICENSE.txt" 2>/dev/null
  echo "Loader: $BN/version.dll copied (Ultimate ASI Loader)."
fi

# 2. Proton: let it load version.dll from the game folder (Wine prefers its own copy otherwise)
if steam_copy; then
  PFX=0; PFXSEEN=0
  while IFS= read -r r; do
    [ -n "$r" ] || continue
    PFXSEEN=1
    pfx=$(dirname "$r")
    for i in 1 2 3 4 5 6 7 8 9 10; do prefix_busy "$pfx" || break; sleep 1; done
    prefix_busy "$pfx" && die "Proton is still running for this game. Wait a few seconds and run this again."
    if prefix_has "$r"; then
      echo "Proton prefix: override already set."; PFX=1; continue
    fi
    if LC_ALL=C awk '/^\[Software\\\\Wine\\\\DllOverrides\]/ {f=1; next} f && /^$/ {f=0} f && /^"\*?version"=/ {found=1} END {exit !found}' "$r"; then
      echo "Proton prefix: a different setting for version.dll is already there. Left alone: $r"; continue
    fi
    LC_ALL=C grep -q '^\[Software\\\\Wine\\\\DllOverrides\]' "$r" || { echo "Proton prefix: no DLL override list in $r. Left alone."; continue; }
    cp -p "$r" "$r.grassfix-backup" || die "Could not back up $r."
    LC_ALL=C awk -v line="$LINE" '
      /^\[Software\\\\Wine\\\\DllOverrides\]/ {f=1}
      f && /^$/ {print line; f=0}
      {print}
      END {if (f) print line}' "$r.grassfix-backup" > "$r.grassfix-tmp" && mv -f "$r.grassfix-tmp" "$r" ||
      die "Could not edit $r (backup: $r.grassfix-backup)."
    echo "Proton prefix: override added (backup: user.reg.grassfix-backup)."; PFX=1
  done < <(steam_libs | while IFS= read -r lib; do
             r=$lib/steamapps/compatdata/379430/pfx/user.reg; [ -f "$r" ] && echo "$(cd "$(dirname "$r")" && pwd -P)/user.reg"
           done | awk '!seen[$0]++')
  [ $PFXSEEN = 1 ] || echo "Proton prefix: none found for this game yet (it appears after the first start)."

  # 3. Steam launch option (Steam must be closed)
  LO=0; LOSKIP=
  mapfile -t cfgs < <(user_configs)
  if [ ${#cfgs[@]} -eq 0 ]; then
    echo "Steam launch option: no Steam user settings found."; LOSKIP=nosteam
  elif ! command -v python3 >/dev/null; then
    echo "Steam launch option: python3 is missing, so it can't be added automatically."; LOSKIP=nopython
  elif lo_py check "${cfgs[@]}"; then
    echo "Steam launch option: already set."; LO=1
  elif ! wait_steam_closed; then
    LOSKIP=running
  else
    echo "Steam launch option:"
    lo_py add "${cfgs[@]}" && LO=1
  fi
  if [ $LO = 0 ]; then
    SUG=
    CONFLICT=0
    if [ ${#cfgs[@]} -gt 0 ] && command -v python3 >/dev/null; then
      SUG=$(lo_py suggest "${cfgs[@]}" 2>/dev/null)
      lo_py conflict "${cfgs[@]}" && CONFLICT=1
    fi
    echo
    if [ $CONFLICT = 1 ]; then
      echo "IMPORTANT: the fix will not load yet. The game's launch options give version.dll another setting, and that one"
      echo "wins. Change the launch options yourself:"
    elif [ $PFX = 1 ]; then
      echo "Steam launch option: not added. The fix still loads through the Proton prefix setting."
      echo "To add the launch option as well (it survives a reset of the prefix), close Steam and run this"
      echo "again, or add it yourself:"
    else
      echo "IMPORTANT: the fix will not load yet. Close Steam and run this again, or add the launch option yourself:"
    fi
    if [ -n "$SUG" ]; then
      echo "  Steam: right-click Kingdom Come: Deliverance > Properties > General > Launch Options, and set it to:"
      echo "    $SUG"
    else
      echo "  Steam: right-click Kingdom Come: Deliverance > Properties > General > Launch Options. If it is empty, set it to:"
      echo "    WINEDLLOVERRIDES=\"version=n,b\" %command%"
      echo "  If something is there already, keep it:"
      echo "  - without a WINEDLLOVERRIDES in it, put this directly in front of %command%: env WINEDLLOVERRIDES=version=n,b"
      echo "    (no %command% in it: put the line above in front of it);"
      echo "  - with one, add version=n,b to its value (in place of any other version= in it) and put single quotes around"
      echo "    the whole value, for example WINEDLLOVERRIDES='dxgi=n,b;version=n,b'"
    fi
  fi
else
  echo
  echo "IMPORTANT: this copy of the game is not started by Steam. The fix loads only after you add this environment"
  echo "variable to the game's settings in Heroic, Lutris or whatever starts it:"
  echo "    name WINEDLLOVERRIDES, value version=n,b"
fi

rm -f "$GAME/30FPSGrassFix-Uninstall.sh"
cp -f --remove-destination "$SELF/Uninstall-Linux-SteamDeck.sh" "$GAME/30FPSGrassWaterFix-Uninstall.sh" &&
  echo "Uninstaller copied to the game folder: 30FPSGrassWaterFix-Uninstall.sh"
echo
if [ -e "$B/KCDDLSS.asi" ]; then
  echo "Done. Start the game. $BN/KCDGrassWater.log then says for grass and water whether this mod or Native DLSS Support does it."
else
  echo "Done. Start the game. $BN/KCDGrassWater.log then says \"grass fix applied\" and \"ripple fix applied\"."
fi
echo "If KCDGrassWater.log does not appear, the loader did not start: see README.txt."
