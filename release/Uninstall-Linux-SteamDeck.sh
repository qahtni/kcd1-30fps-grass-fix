#!/usr/bin/env bash
# 30 FPS Grass & Water Fix 1.2.3 - uninstaller for Steam Deck / Linux (Proton).
#   bash 30FPSGrassWaterFix-Uninstall.sh       (in the game folder, put there by the installer)
#   bash Uninstall-Linux-SteamDeck.sh [game folder] (in the extracted archive)
# What it does (nothing else):
#   1. Checks the game is closed.
#   2. Deletes Bin/Win64/KCDGrassWater.asi and its .log/.ini/.cmd files, and what is left of the
#      plugins of version 1.1.0 (KCDGrassFix.asi, KCDGrassFix.asi.off, KCDWater.asi).
#   3. Deletes Bin/Win64/version.dll if it is the loader this mod installed and no other .asi
#      plugin is left there (another plugin would still need it).
#   4. If the loader was deleted: removes the line "version"="native,builtin" from the game's
#      Proton prefix and WINEDLLOVERRIDES="version=n,b" from its Steam launch options (Steam has to
#      be closed for that; backups kept). Only for the copy that Steam starts.
set -u

if [ ! -t 1 ] && [ -z "${GAF_TERM:-}" ] && { [ -n "${DISPLAY:-}" ] || [ -n "${WAYLAND_DISPLAY:-}" ]; }; then
  command -v konsole >/dev/null && GAF_TERM=1 exec konsole --hold -e bash "$0" "$@"
  command -v xterm >/dev/null && GAF_TERM=1 exec xterm -hold -e bash "$0" "$@"
fi

UAL_SHA=@UAL_SHA@   # the version.dll this mod installs
LINE='"version"="native,builtin"'
die() { echo; echo "ERROR: $*"; echo "Nothing more was changed."; exit 1; }
@KCD_COMMON@

SELF=$(cd "$(dirname "$0")" && pwd -P)
echo "30 FPS Grass & Water Fix 1.2.3 - uninstall"
# the copy in the game folder works on that folder only: it must never go on to another copy of the game
[ $# = 0 ] && [ "$(basename "$0")" = 30FPSGrassWaterFix-Uninstall.sh ] && set -- "$SELF"
if [ $# -ge 1 ]; then
  is_game "$1" || die "No Kingdom Come: Deliverance in $1 (it is the folder with Bin, Data and Engine)."
  GAME=$(cd "$1" && pwd -P)
else
  mapfile -t found < <(find_game | awk '!seen[$0]++')
  [ ${#found[@]} -ge 1 ] || die "Kingdom Come: Deliverance not found. Run it with the game folder as the first argument."
  [ ${#found[@]} -eq 1 ] || die "Found more than one copy of the game. Run it with the game folder as the first argument."
  GAME=${found[0]}
fi
echo "Game folder: $GAME"
B=$(bin_dir "$GAME"); BN=${B#"$GAME"/}
pgrep -f '[K]ingdomCome\.exe' >/dev/null && die "The game is running. Close it first."

rm -f "$B/KCDGrassWater.asi" "$B/KCDGrassWater.log" "$B/KCDGrassWater.ini" "$B/KCDGrassWater.cmd" "$B/KCDGrassFix.asi" "$B/KCDGrassFix.asi.off" \
  "$B/KCDGrassFix.log" "$B/KCDWater.asi" "$B/KCDWater.log" "$B/KCDWater.ini" "$B/KCDWater.cmd" ||
  die "Could not delete the plugin from $B (no permission?)."
echo "Plugin: $BN/KCDGrassWater.asi removed."
[ -e "$B/KCDDLSS.asi" ] && echo "Note: Native DLSS Support is still installed and keeps its own grass and water fix."
LOADER_GONE=0
if [ ! -e "$B/version.dll" ]; then
  echo "Loader: no version.dll there."; LOADER_GONE=1
elif [ "$(sha "$B/version.dll")" != "$UAL_SHA" ]; then
  echo "Loader: $BN/version.dll is not the file this mod installs. Left alone."
elif other_asi; then
  echo "Loader: another .asi plugin is still in $BN. version.dll left in place for it."
else
  rm -f "$B/version.dll" "$B/Ultimate-ASI-Loader-LICENSE.txt" || die "Could not delete $BN/version.dll (no permission?)."
  echo "Loader: $BN/version.dll removed."; LOADER_GONE=1
fi

if [ $LOADER_GONE = 1 ] && ! steam_copy; then
  echo "This copy is not started by Steam: Steam's settings are left alone. You can remove the environment variable"
  echo "WINEDLLOVERRIDES (value version=n,b) from the game's settings in Heroic or Lutris; it does nothing without the loader."
elif [ $LOADER_GONE = 1 ] && other_steam_copy; then
  echo "Steam settings: left alone, another copy of the game in Steam still has a loader and needs them."
elif [ $LOADER_GONE = 1 ] && [ -n "$(lost_steam_copy)" ]; then
  echo "Steam settings: left alone. Steam also has the game in $(lost_steam_copy | head -n 1),"
  echo "a drive that is not connected now, and a copy there may need them. Without the loader they do nothing."
elif [ $LOADER_GONE = 1 ]; then
  while IFS= read -r r; do
    [ -n "$r" ] || continue
    prefix_has "$r" || continue
    pfx=$(dirname "$r")
    for i in 1 2 3 4 5 6 7 8 9 10; do prefix_busy "$pfx" || break; sleep 1; done
    prefix_busy "$pfx" && die "Proton is still running for this game. Wait a few seconds and run this again."
    cp -p "$r" "$r.grassfix-backup" || die "Could not back up $r."
    LC_ALL=C awk -v line="$LINE" '
      /^\[Software\\\\Wine\\\\DllOverrides\]/ {f=1}
      f && /^$/ {f=0}
      f && $0 == line {next}
      {print}' "$r.grassfix-backup" > "$r.grassfix-tmp" && mv -f "$r.grassfix-tmp" "$r" ||
      die "Could not edit $r (backup: $r.grassfix-backup)."
    echo "Proton prefix: override removed (backup: user.reg.grassfix-backup)."
  done < <(steam_libs | while IFS= read -r lib; do
             r=$lib/steamapps/compatdata/379430/pfx/user.reg; [ -f "$r" ] && echo "$(cd "$(dirname "$r")" && pwd -P)/user.reg"
           done | awk '!seen[$0]++')
  mapfile -t cfgs < <(user_configs)
  if [ ${#cfgs[@]} -gt 0 ] && command -v python3 >/dev/null && { lo_py check "${cfgs[@]}"; [ $? = 3 ]; }; then
    echo "Steam launch option: not set, nothing to remove."
  elif [ ${#cfgs[@]} -gt 0 ]; then
    if ! command -v python3 >/dev/null || ! wait_steam_closed; then
      echo "Steam launch option: not changed. Remove WINEDLLOVERRIDES=\"version=n,b\" from the game's launch options"
      echo "yourself (Properties > General > Launch Options). Left in place it does nothing without the loader."
    else
      echo "Steam launch option:"
      lo_py remove "${cfgs[@]}"
    fi
  fi
fi

rm -f "$GAME/30FPSGrassFix-Uninstall.sh" "$GAME/30FPSGrassWaterFix-Uninstall.sh"
echo
if [ -e "$B/KCDDLSS.asi" ]; then echo "Done. This mod is removed. Native DLSS Support can still make grass and ripples smooth."
else echo "Done. The game is back to its original grass and water ripple animation."; fi
