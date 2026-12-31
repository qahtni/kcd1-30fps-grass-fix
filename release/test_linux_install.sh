#!/usr/bin/env bash
# Unit tests for Install-/Uninstall-Linux-SteamDeck.sh against fake Steam setups (no real game,
# no real Steam is touched: HOME points into a temp folder, pgrep is a stand-in).
#   bash test_linux_install.sh BUILT_FOLDER     (dist/single/30FPSGrassWaterFix, made by build_release.sh)
set -u
PKG=$(cd "$1" && pwd -P)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
PASS=0; FAIL=0
ok() { PASS=$((PASS + 1)); echo "  ok   $1"; }
bad() { FAIL=$((FAIL + 1)); echo "  FAIL $1"; [ -n "${OUT:-}" ] && sed 's/^/       | /' "$T/out" | tail -n 25; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }
mkdir -p "$T/bin"
cat > "$T/bin/pgrep" <<'P'
#!/bin/bash
case "$1 $2" in
  "-x steam") n=$(cat "$FAKE/steam_left" 2>/dev/null || echo 0)
              if [ "$n" -gt 0 ]; then echo $((n - 1)) > "$FAKE/steam_left"; echo 4242; exit 0; fi; exit 1;;
  "-f "*) [ -e "$FAKE/game" ] && { echo 4343; exit 0; }; exit 1;;
  "-x wineserver") p=$(cat "$FAKE/wineserver" 2>/dev/null) && kill -0 "$p" 2>/dev/null && { echo "$p"; exit 0; };;
esac
exit 1
P
printf '#!/bin/bash\necho x >> "$FAKE/slept"; exec /bin/sleep 0.1\n' > "$T/bin/sleep"   # the scripts' waits, ten times faster and counted
chmod 755 "$T/bin/pgrep" "$T/bin/sleep"

setup() {  # fresh fake home: Steam root + second library holding the game and its prefix
  rm -rf "$T/h" "$T/lib2" "$T/fake"; mkdir -p "$T/fake"
  H=$T/h; ST=$H/.local/share/Steam; L2=$T/lib2
  GAME=$L2/steamapps/common/KingdomComeDeliverance; B=$GAME/Bin/Win64
  REG=$L2/steamapps/compatdata/379430/pfx/user.reg
  LC1=$ST/userdata/111/config/localconfig.vdf; LC2=$ST/userdata/222/config/localconfig.vdf
  mkdir -p "$ST/steamapps" "$B" "$(dirname "$REG")" "$(dirname "$LC1")" "$(dirname "$LC2")" "$H/.steam"
  ln -s "$ST" "$H/.steam/steam"
  printf '"libraryfolders"\n{\n\t"0"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n\t"1"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n}\n' "$ST" "$L2" > "$ST/steamapps/libraryfolders.vdf"
  echo exe > "$B/KingdomCome.exe"
  printf 'WINE REGISTRY Version 2\n;; All keys relative to \\\\User\\\\S-1-5-21-0-0-0-1000\n\n#arch=win64\n\n[Control Panel\\\\Desktop] 1793000000\n#time=1dc4e0000000000\n"ActiveWndTrkTimeout"=dword:00000000\n\n[Software\\\\Wine\\\\DllOverrides] 1793000000\n#time=1dc4e0000000000\n"atl100"="native,builtin"\n"msvcp140"="native,builtin"\n\n[Software\\\\Wine\\\\Drivers] 1793000000\n"Audio"="pulse"\n' > "$REG"
  for u in 1 2; do
    f=$LC1; [ $u = 2 ] && f=$LC2
    {
      printf '"UserLocalConfigStore"\n{\n\t"Software"\n\t{\n\t\t"Valve"\n\t\t{\n\t\t\t"Steam"\n\t\t\t{\n\t\t\t\t"apps"\n\t\t\t\t{\n'
      printf '\t\t\t\t\t"220"\n\t\t\t\t\t{\n\t\t\t\t\t\t"LastPlayed"\t\t"1700000000"\n\t\t\t\t\t\t"LaunchOptions"\t\t"-novid \\"quoted\\""\n\t\t\t\t\t}\n'
      [ $u = 1 ] && printf '\t\t\t\t\t"379430"\n\t\t\t\t\t{\n\t\t\t\t\t\t"LastPlayed"\t\t"1793894029"\n\t\t\t\t\t\t"cloud"\n\t\t\t\t\t\t{\n\t\t\t\t\t\t\t"last_sync_state"\t\t"synchronized"\n\t\t\t\t\t\t}\n\t\t\t\t\t\t"LaunchOptions"\t\t"+exec user.cfg -devmode"\n\t\t\t\t\t\t"Playtime2wks"\t\t"969"\n\t\t\t\t\t}\n'
      printf '\t\t\t\t}\n\t\t\t\t"other"\t\t"x"\n\t\t\t}\n\t\t}\n\t}\n\t"friends"\n\t{\n\t\t"x"\t\t"y"\n\t}\n}\n'
    } > "$f"
  done
  touch -d "1 hour ago" "$LC2"   # the account in use is the newest one
  cp -p "$REG" "$T/fake/reg.orig"; cp -p "$LC1" "$T/fake/lc1.orig"; cp -p "$LC2" "$T/fake/lc2.orig"
}
run() {  # run SCRIPT [args]; stdin from $IN if set; output in $T/out, status in RC
  env -u DISPLAY -u WAYLAND_DISPLAY HOME="$H" PATH="$T/bin:$PATH" FAKE="$T/fake" GAF_TERM=1 bash "$@" < "${IN:-/dev/null}" > "$T/out" 2>&1; RC=$?
}
run_tty() {  # same with a terminal (script), answers in $1
  local cmd; printf -v cmd '%q ' env -u DISPLAY -u WAYLAND_DISPLAY HOME="$H" PATH="$T/bin:$PATH" FAKE="$T/fake" GAF_TERM=1 bash "$@"
  { sleep 1; printf '%s\n' "$ANSWER"; sleep 3; } | script -qec "$cmd" /dev/null > "$T/out" 2>&1; RC=$?
}
cat > "$T/lo.py" <<'P'
import re, sys
s = open(sys.argv[1]).read()
i = s.find('"379430"')
if i < 0: print("<none>"); sys.exit()
d, j = 0, s.index("{", i)
for k in range(j, len(s)):
    d += {"{": 1, "}": -1}.get(s[k], 0)
    if d == 0: break
m = re.search(r'"LaunchOptions"\s+"((?:[^"\\]|\\.)*)"', s[j:k])
print(m.group(1) if m else "<none>")
P
lo() { python3 -I "$T/lo.py" "$1"; }
WANT='WINEDLLOVERRIDES=\"version=n,b\" %command% +exec user.cfg -devmode'
asi_sha() { sha256sum "$PKG/install/$1" | cut -d' ' -f1; }
regline() { grep -cxF '"version"="native,builtin"' "$REG"; }
OUT=1

echo "1. install, Steam closed"
setup; run "$PKG/Install-Linux-SteamDeck.sh"
check "exit 0" '[ $RC = 0 ]'
check "plugin + loader copied" '[ "$(sha256sum "$B/KCDGrassWater.asi" | cut -d" " -f1)" = "$(asi_sha KCDGrassWater.asi)" ] && [ "$(sha256sum "$B/version.dll" | cut -d" " -f1)" = "$(asi_sha version.dll)" ]'
check "prefix line added once, inside DllOverrides" '[ "$(regline)" = 1 ] && awk "/DllOverrides/{f=1} f&&/^\$/{exit} f&&/\"version\"=\"native,builtin\"/{ok=1} END{exit !ok}" "$REG"'
check "prefix: only that line changed" '[ "$(diff "$T/fake/reg.orig" "$REG" | grep -c "^[<>]")" = 1 ]'
check "launch option user 111" '[ "$(lo "$LC1")" = "$WANT" ]'
check "user 111: only that line changed" '[ "$(diff "$T/fake/lc1.orig" "$LC1" | grep -c "^[<>]")" = 2 ]'
check "launch option user 222 (block created)" '[ "$(lo "$LC2")" = "WINEDLLOVERRIDES=\\\"version=n,b\\\" %command%" ]'
check "other game untouched" 'grep -qF "\"-novid \\\"quoted\\\"\"" "$LC1"'
check "backups kept" '[ -f "$REG.grassfix-backup" ] && [ -f "$LC1.grassfix-backup" ]'
check "uninstaller in game folder" '[ -x "$GAME/30FPSGrassWaterFix-Uninstall.sh" ] || [ -f "$GAME/30FPSGrassWaterFix-Uninstall.sh" ]'
cp -p "$LC1" "$T/fake/lc1.after"

echo "2. install again"
run "$PKG/Install-Linux-SteamDeck.sh"
check "exit 0, says already set" '[ $RC = 0 ] && grep -q "already set" "$T/out"'
check "no second prefix line" '[ "$(regline)" = 1 ]'
check "launch options unchanged" 'cmp -s "$LC1" "$T/fake/lc1.after"'

echo "3. uninstall from the game folder"
run "$GAME/30FPSGrassWaterFix-Uninstall.sh"
check "exit 0" '[ $RC = 0 ]'
check "files gone" '[ ! -e "$B/KCDGrassWater.asi" ] && [ ! -e "$B/version.dll" ] && [ ! -e "$B/Ultimate-ASI-Loader-LICENSE.txt" ] && [ ! -e "$GAME/30FPSGrassWaterFix-Uninstall.sh" ]'
check "prefix back to the original bytes" 'cmp -s "$REG" "$T/fake/reg.orig"'
check "user 111 back to the original bytes" 'cmp -s "$LC1" "$T/fake/lc1.orig"'
check "user 222 has no override left" '! grep -q WINEDLLOVERRIDES "$LC2"'
check "game exe still there" '[ -f "$B/KingdomCome.exe" ]'

echo "4. install, Steam running, no terminal"
setup; echo 1000 > "$T/fake/steam_left"; run "$PKG/Install-Linux-SteamDeck.sh"
check "exit 0, prefix set" '[ $RC = 0 ] && [ "$(regline)" = 1 ]'
check "launch options not touched" 'cmp -s "$LC1" "$T/fake/lc1.orig" && cmp -s "$LC2" "$T/fake/lc2.orig"'
check "tells the user, with their full launch line" 'grep -q "still loads through the Proton prefix" "$T/out" && grep -qF "WINEDLLOVERRIDES=\"version=n,b\" %command% +exec user.cfg -devmode" "$T/out"'

echo "4b. install again with Steam running, launch option already there"
setup; run "$PKG/Install-Linux-SteamDeck.sh"; echo 1000 > "$T/fake/steam_left"; run "$PKG/Install-Linux-SteamDeck.sh"
check "says already set, no prompt, no note" '[ $RC = 0 ] && grep -q "launch option: already set" "$T/out" && ! grep -q "Steam is running" "$T/out"'
echo "4c. uninstall, Steam running, launch option never set"
setup; echo 1000 > "$T/fake/steam_left"; run "$PKG/Install-Linux-SteamDeck.sh"; run "$GAME/30FPSGrassWaterFix-Uninstall.sh"
check "nothing to remove, no prompt" '[ $RC = 0 ] && grep -q "not set, nothing to remove" "$T/out" && ! grep -q "Steam is running" "$T/out" && cmp -s "$REG" "$T/fake/reg.orig"'

echo "5. install, Steam running, game never started (no prefix)"
setup; rm -rf "$T/lib2/steamapps/compatdata"; echo 1000 > "$T/fake/steam_left"; run "$PKG/Install-Linux-SteamDeck.sh"
check "exit 0, IMPORTANT note" '[ $RC = 0 ] && grep -q "IMPORTANT: the fix will not load yet" "$T/out"'

echo "6. install, no prefix, Steam closed"
setup; rm -rf "$T/lib2/steamapps/compatdata"; run "$PKG/Install-Linux-SteamDeck.sh"
check "launch option set, no IMPORTANT note" '[ $RC = 0 ] && [ "$(lo "$LC1")" = "$WANT" ] && ! grep -q IMPORTANT "$T/out"'

if command -v script >/dev/null; then
  echo "7. install in a terminal, Steam running, user closes it and presses Enter"
  setup; echo 1 > "$T/fake/steam_left"; ANSWER=""; run_tty "$PKG/Install-Linux-SteamDeck.sh"
  check "asked to close Steam" 'grep -q "Close Steam now" "$T/out"'
  check "launch option set after Enter" '[ "$(lo "$LC1")" = "$WANT" ]'
  echo "8. install in a terminal, Steam running, user types S"
  setup; echo 1000 > "$T/fake/steam_left"; ANSWER=s; run_tty "$PKG/Install-Linux-SteamDeck.sh"
  check "skipped, launch options untouched, told what to type" 'cmp -s "$LC1" "$T/fake/lc1.orig" && grep -q "add it yourself" "$T/out"'
else
  echo "7./8. skipped: no 'script' command for a terminal"
fi

echo "9. game running"
setup; touch "$T/fake/game"; run "$PKG/Install-Linux-SteamDeck.sh"
check "refused, nothing changed" '[ $RC = 1 ] && [ ! -e "$B/KCDGrassWater.asi" ] && cmp -s "$REG" "$T/fake/reg.orig" && cmp -s "$LC1" "$T/fake/lc1.orig"'

echo "10. another version.dll already there"
setup; echo other > "$B/version.dll"; run "$PKG/Install-Linux-SteamDeck.sh"
check "left alone, plugin copied" '[ $RC = 0 ] && [ "$(cat "$B/version.dll")" = other ] && [ -f "$B/KCDGrassWater.asi" ] && grep -q "different file. Left alone" "$T/out"'
run "$GAME/30FPSGrassWaterFix-Uninstall.sh"
check "uninstall keeps the other version.dll" '[ "$(cat "$B/version.dll")" = other ] && [ ! -e "$B/KCDGrassWater.asi" ]'

echo "11. damaged download"
setup; cp -a "$PKG" "$T/pkg"; echo x >> "$T/pkg/install/KCDGrassWater.asi"; run "$T/pkg/Install-Linux-SteamDeck.sh"; rm -rf "$T/pkg"
check "refused, nothing changed" '[ $RC = 1 ] && [ ! -e "$B/KCDGrassWater.asi" ] && grep -q damaged "$T/out"'

echo "12. uninstall while another .asi plugin remains"
setup; run "$PKG/Install-Linux-SteamDeck.sh"; echo p > "$B/Other.asi"; run "$GAME/30FPSGrassWaterFix-Uninstall.sh"
check "loader, prefix line and launch option kept" '[ -f "$B/version.dll" ] && [ "$(regline)" = 1 ] && [ "$(lo "$LC1")" = "$WANT" ] && [ ! -e "$B/KCDGrassWater.asi" ]'

echo "13. prefix already sets version.dll differently"
setup; sed -i 's/^"atl100"=/"version"="builtin"\n"atl100"=/' "$REG"; cp -p "$REG" "$T/fake/reg.orig"; run "$PKG/Install-Linux-SteamDeck.sh"
check "prefix left alone, launch option still set" 'cmp -s "$REG" "$T/fake/reg.orig" && [ "$(lo "$LC1")" = "$WANT" ]'

echo "14. uninstall with Steam running, no terminal"
setup; run "$PKG/Install-Linux-SteamDeck.sh"; echo 1000 > "$T/fake/steam_left"; run "$GAME/30FPSGrassWaterFix-Uninstall.sh"
check "files + prefix removed, launch option left, user told" '[ ! -e "$B/version.dll" ] && cmp -s "$REG" "$T/fake/reg.orig" && [ "$(lo "$LC1")" = "$WANT" ] && grep -q "Remove WINEDLLOVERRIDES" "$T/out"'

old110() { echo g > "$B/KCDGrassFix.asi"; echo l > "$B/KCDGrassFix.log"; echo w > "$B/KCDWater.asi"; echo l > "$B/KCDWater.log"; cp "$PKG/install/version.dll" "$B/version.dll"; }
noold() { for f in KCDGrassFix.asi KCDGrassFix.asi.off KCDGrassFix.log KCDWater.asi KCDWater.log KCDWater.ini KCDWater.cmd; do [ ! -e "$B/$f" ] || return 1; done; }
echo "15. update from 1.1.0"
setup; old110; echo old > "$GAME/30FPSGrassWaterFix-Uninstall.sh"; run "$PKG/Install-Linux-SteamDeck.sh"
check "both old plugins gone, the new one in, new uninstaller" '[ $RC = 0 ] && noold && [ -f "$B/KCDGrassWater.asi" ] && [ ! -e "$B/KCDGrassWater.ini" ] && grep -q "Old version" "$T/out" && ! grep -qx old "$GAME/30FPSGrassWaterFix-Uninstall.sh"'
setup; old110; echo "mode 0" > "$B/KCDWater.ini"; run "$PKG/Install-Linux-SteamDeck.sh"
check "the water setting is kept" 'noold && [ "$(cat "$B/KCDGrassWater.ini")" = "mode 0" ]'
echo "mode 1" > "$B/KCDGrassWater.ini"; run "$PKG/Install-Linux-SteamDeck.sh"
check "installing again keeps KCDGrassWater.ini" '[ "$(cat "$B/KCDGrassWater.ini")" = "mode 1" ] && ! grep -q "Old version" "$T/out"'

echo "16. Native DLSS Support installed, 1.1.0 had set the grass plugin aside for it"
setup; old110; mv "$B/KCDGrassFix.asi" "$B/KCDGrassFix.asi.off"; echo d > "$B/KCDDLSS.asi"; run "$PKG/Install-Linux-SteamDeck.sh"
check "old files and .off gone, new plugin in, DLSS mod untouched" '[ $RC = 0 ] && noold && [ -f "$B/KCDGrassWater.asi" ] && [ "$(cat "$B/KCDDLSS.asi")" = d ] && grep -q "only one of them does it" "$T/out"'
run "$GAME/30FPSGrassWaterFix-Uninstall.sh"
check "uninstall: plugin gone, DLSS mod and loader kept" '[ $RC = 0 ] && [ ! -e "$B/KCDGrassWater.asi" ] && [ -f "$B/KCDDLSS.asi" ] && [ -f "$B/version.dll" ] && [ "$(regline)" = 1 ] && [ "$(lo "$LC1")" = "$WANT" ]'

echo "17. old plugins copied back by hand after the update, then uninstall"
setup; run "$PKG/Install-Linux-SteamDeck.sh"; old110; run "$GAME/30FPSGrassWaterFix-Uninstall.sh"
check "everything gone, loader too" '[ $RC = 0 ] && noold && [ ! -e "$B/KCDGrassWater.asi" ] && [ ! -e "$B/version.dll" ]'

echo "18. update from 1.0.0"
setup; echo old > "$GAME/30FPSGrassFix-Uninstall.sh"; echo g > "$B/KCDGrassFix.asi"; run "$PKG/Install-Linux-SteamDeck.sh"
check "old uninstaller and plugin removed, new files in" '[ $RC = 0 ] && noold && [ ! -e "$GAME/30FPSGrassFix-Uninstall.sh" ] && [ -f "$B/KCDGrassWater.asi" ] && [ -f "$GAME/30FPSGrassWaterFix-Uninstall.sh" ]'

echo "19. next to the other plugin mods (CPU Performance Patch): uninstall leaves them working"
setup; run "$PKG/Install-Linux-SteamDeck.sh"; echo p > "$B/KCDPerf.asi"; echo i > "$B/KCDPerf.ini"; run "$GAME/30FPSGrassWaterFix-Uninstall.sh"
check "KCDPerf files, loader, prefix line and launch option kept" '[ "$(cat "$B/KCDPerf.asi")" = p ] && [ "$(cat "$B/KCDPerf.ini")" = i ] && [ -f "$B/version.dll" ] && [ "$(regline)" = 1 ] && [ "$(lo "$LC1")" = "$WANT" ]'

setlo() { python3 -I - "$1" "$2" <<'P'
import re, sys
s = open(sys.argv[1]).read(); i = s.index('"379430"'); j = s.index('"LaunchOptions"', i); k = s.index("\n", j)
open(sys.argv[1], "w").write(s[:j] + '"LaunchOptions"\t\t"' + sys.argv[2].replace("\\", "\\\\").replace('"', '\\"') + '"' + s[k:])
P
}
heroic() {  # a Heroic copy of the game (Epic layout) in $1
  HG=$1; HB=$HG/Bin/Win64MasterMasterEpicPGO; mkdir -p "$HB" "$H/.config/heroic/legendaryConfig/legendary"; echo exe > "$HB/KingdomCome.exe"
  printf '{\n "Eel": {\n  "install_path": "%s"\n }\n}\n' "$HG" > "$H/.config/heroic/legendaryConfig/legendary/installed.json"
}
wineserver() { env WINEPREFIX="$(dirname "$REG")/" /bin/sleep "$1" & WS=$!; echo $WS > "$T/fake/wineserver"; }   # Proton writes the slash at the end

echo "20. only a Heroic copy, Steam installed too"
setup; rm -rf "$GAME"; heroic "$H/Heroic Games/KCD"; run "$PKG/Install-Linux-SteamDeck.sh"
check "files in the Epic folder, told to set the variable in Heroic" '[ $RC = 0 ] && [ -f "$HB/KCDGrassWater.asi" ] && [ -f "$HB/version.dll" ] && grep -q "not started by Steam" "$T/out" && grep -q "name WINEDLLOVERRIDES, value version=n,b" "$T/out"'
check "Steam's settings untouched" 'cmp -s "$LC1" "$T/fake/lc1.orig" && cmp -s "$LC2" "$T/fake/lc2.orig" && cmp -s "$REG" "$T/fake/reg.orig"'
echo "21. a Steam copy with another plugin mod and a Heroic copy: uninstall from the Heroic one"
setup; run "$PKG/Install-Linux-SteamDeck.sh"; echo p > "$B/KCDPerf.asi"; heroic "$H/Games/KCD"; run "$PKG/Install-Linux-SteamDeck.sh" "$HG"; run "$HG/30FPSGrassWaterFix-Uninstall.sh"
check "Heroic copy clean" '[ $RC = 0 ] && [ ! -e "$HB/KCDGrassWater.asi" ] && [ ! -e "$HB/version.dll" ]'
check "the Steam copy still loads its plugins" '[ -f "$B/version.dll" ] && [ "$(regline)" = 1 ] && [ "$(lo "$LC1")" = "$WANT" ]'
echo "22. Proton is still shutting down"
setup; env WINEPREFIX="$(dirname "$REG")/" /bin/bash -c 'while [ ! -s "$1" ]; do /bin/sleep 0.02; done' x "$T/fake/slept" & WS=$!; echo $WS > "$T/fake/wineserver"   # ends once the installer has waited
run "$PKG/Install-Linux-SteamDeck.sh"
check "waited for it, then set the prefix line" '[ $RC = 0 ] && ! kill -0 $WS 2>/dev/null && [ -s "$T/fake/slept" ] && [ "$(regline)" = 1 ]'
setup; wineserver 30; run "$PKG/Install-Linux-SteamDeck.sh"; kill $WS
check "still there after ten waits: stops, prefix untouched" '[ $RC = 1 ] && [ "$(wc -l < "$T/fake/slept")" = 10 ] && grep -q "Proton is still running" "$T/out" && cmp -s "$REG" "$T/fake/reg.orig"'
echo "23. the game folder is a link to another drive"
setup; mkdir -p "$T/lib2/disk"; mv "$GAME" "$T/lib2/disk/KCD"; ln -s "$T/lib2/disk/KCD" "$GAME"; run "$PKG/Install-Linux-SteamDeck.sh"
check "found by itself, Steam settings set" '[ $RC = 0 ] && [ -f "$B/KCDGrassWater.asi" ] && [ "$(regline)" = 1 ] && [ "$(lo "$LC1")" = "$WANT" ]'
run "$PKG/Uninstall-Linux-SteamDeck.sh" "$GAME"
check "uninstall through the link" '[ $RC = 0 ] && [ ! -e "$B/version.dll" ] && cmp -s "$REG" "$T/fake/reg.orig" && cmp -s "$LC1" "$T/fake/lc1.orig"'
echo "24. Win64 is a link, another plugin mod is in it"
setup; mv "$B" "$T/lib2/w64"; ln -s "$T/lib2/w64" "$B"; run "$PKG/Install-Linux-SteamDeck.sh"; echo p > "$B/KCDPerf.asi"; run "$GAME/30FPSGrassWaterFix-Uninstall.sh"
check "the loader stays for it" '[ $RC = 0 ] && [ ! -e "$B/KCDGrassWater.asi" ] && [ -f "$B/version.dll" ] && [ "$(regline)" = 1 ]'
echo "25. a second Steam account that never started a game"
setup; printf '"UserLocalConfigStore"\n{\n\t"friends"\n\t{\n\t}\n}\n' > "$LC2"; cp -p "$LC2" "$T/fake/lc2.orig"; run "$PKG/Install-Linux-SteamDeck.sh"
check "no false alarm, its file untouched" '[ $RC = 0 ] && [ "$(lo "$LC1")" = "$WANT" ] && ! grep -q -e "not added" -e IMPORTANT "$T/out" && cmp -s "$LC2" "$T/fake/lc2.orig"'
echo 1000 > "$T/fake/steam_left"; run "$PKG/Install-Linux-SteamDeck.sh"
check "again with Steam open: already set" 'grep -q "launch option: already set" "$T/out"'
echo "26. launch options with other settings for version.dll"
setup; rm "$LC2"; setlo "$LC1" 'WINEDLLOVERRIDES="version,dinput8=n,b" %command%'; cp -p "$LC1" "$T/fake/lc1.orig"; run "$PKG/Install-Linux-SteamDeck.sh"
check "a group with the right setting is accepted" 'grep -q "launch option: already set" "$T/out" && cmp -s "$LC1" "$T/fake/lc1.orig"'
setup; rm "$LC2"; setlo "$LC1" 'WINEDLLOVERRIDES="d3d9=n;version,dinput8=b" %command% -x'; cp -p "$LC1" "$T/fake/lc1.orig"; run "$PKG/Install-Linux-SteamDeck.sh"
check "another setting is left alone, with a line that can be typed in" 'cmp -s "$LC1" "$T/fake/lc1.orig" && grep -qxF "    WINEDLLOVERRIDES=\"d3d9=n;dinput8=b;version=n,b\" %command% -x" "$T/out"'
setup; rm "$LC2"; setlo "$LC1" 'WINEDLLOVERRIDES=dinput8="n,b" %command%'; cp -p "$LC1" "$T/fake/lc1.orig"; run "$PKG/Install-Linux-SteamDeck.sh"
check "unusual quotes: left alone, told to keep what is there" 'cmp -s "$LC1" "$T/fake/lc1.orig" && grep -q "cannot edit" "$T/out" && grep -q "already, keep it" "$T/out"'
setup; rm "$LC2"; setlo "$LC1" 'bash -c "export WINEDLLOVERRIDES=dxgi=n,b && exec %command%"'; cp -p "$LC1" "$T/fake/lc1.orig"; run "$PKG/Install-Linux-SteamDeck.sh"
check "a setting inside quotes: left alone" 'cmp -s "$LC1" "$T/fake/lc1.orig" && grep -q "cannot edit" "$T/out"'
setup; rm "$LC2"; setlo "$LC1" 'WINEDLLOVERRIDES="version=b" %command%'; run "$PKG/Install-Linux-SteamDeck.sh"; cp "$T/out" "$T/o1"; setup; rm "$LC2"; setlo "$LC1" 'env "WINEDLLOVERRIDES=version=b" %command%'; run "$PKG/Install-Linux-SteamDeck.sh"
check "prefix set, but another setting in the launch options wins: says the fix will not load" '[ "$(regline)" = 1 ] && grep -q "IMPORTANT: the fix will not load yet" "$T/out" && ! grep -q "still loads" "$T/out" && grep -q "IMPORTANT: the fix will not load yet" "$T/o1" && ! grep -q "still loads" "$T/o1"'
setup; rm "$LC2"; setlo "$LC1" 'cd /tmp && gamemoderun %command%'; run "$PKG/Install-Linux-SteamDeck.sh"
check "several commands: options untouched, the whole line to enter is shown" '[ "$(lo "$LC1")" = "cd /tmp && gamemoderun %command%" ] && grep -qF "    cd /tmp && gamemoderun env WINEDLLOVERRIDES=version=n,b %command%" "$T/out" && grep -q "still loads" "$T/out"'
echo "27. archive extracted into the folder of another copy"
setup; HG=$T/lib2/other; HB=$HG/Bin/Win64; mkdir -p "$HB"; echo exe > "$HB/KingdomCome.exe"; cp -a "$PKG" "$HG/30FPSGrassWaterFix"; run "$HG/30FPSGrassWaterFix/Install-Linux-SteamDeck.sh"
check "that copy gets it, the Steam copy stays as it was" '[ $RC = 0 ] && [ -f "$HB/KCDGrassWater.asi" ] && [ ! -e "$B/KCDGrassWater.asi" ] && cmp -s "$REG" "$T/fake/reg.orig"'
if [ "$(id -u)" != 0 ]; then
  echo "28. uninstall without write permission"
  setup; run "$PKG/Install-Linux-SteamDeck.sh"; chmod 555 "$B"; run "$GAME/30FPSGrassWaterFix-Uninstall.sh"; chmod 755 "$B"
  check "says so, no Done" '[ $RC = 1 ] && grep -q "Could not delete the plugin" "$T/out" && ! grep -q "^Done" "$T/out" && [ -f "$B/version.dll" ] && [ "$(regline)" = 1 ]'
fi
echo "29. Flatpak Steam"
setup; mkdir -p "$H/.var/app/com.valvesoftware.Steam/.local/share"; rm "$H/.steam/steam"; mv "$ST" "$H/.var/app/com.valvesoftware.Steam/.local/share/Steam"; ST=$H/.var/app/com.valvesoftware.Steam/.local/share/Steam; LC1=$ST/userdata/111/config/localconfig.vdf
run "$PKG/Install-Linux-SteamDeck.sh"
check "game found, both settings set" '[ $RC = 0 ] && [ -f "$B/KCDGrassWater.asi" ] && [ "$(regline)" = 1 ] && [ "$(lo "$LC1")" = "$WANT" ]'

echo "30. Heroic: Kingdom Come 2 next to the game, other letters and a comma in the path"
setup; rm -rf "$GAME"; K2="$H/Heroic/KingdomComeDeliverance2"; mkdir -p "$K2/Bin/Win64MasterMasterEpicPGO"; echo exe > "$K2/Bin/Win64MasterMasterEpicPGO/KingdomCome.exe"; heroic "$H/Hüte, größer/KCD"
python3 -I -c 'import json, sys; json.dump({"a": {"install_path": sys.argv[1]}, "b": {"install_path": sys.argv[2]}}, open(sys.argv[3], "w"), indent=1)' "$K2" "$HG" "$H/.config/heroic/legendaryConfig/legendary/installed.json"
run "$PKG/Install-Linux-SteamDeck.sh"
check "the right one gets it" '[ $RC = 0 ] && [ -f "$HB/KCDGrassWater.asi" ] && [ ! -e "$K2/Bin/Win64MasterMasterEpicPGO/KCDGrassWater.asi" ]'
mkdir -p "$T/lib2/k/Data/Levels/trosecko" "$T/lib2/k/Bin/Win64"; echo exe > "$T/lib2/k/Bin/Win64/KingdomCome.exe"; run "$PKG/Install-Linux-SteamDeck.sh" "$T/lib2/k"
check "Kingdom Come 2 in a folder with another name is refused" '[ $RC = 1 ] && [ ! -e "$T/lib2/k/Bin/Win64/KCDGrassWater.asi" ]'

setup; mkdir -p "$T/lib2/k/Data/Levels/trosecko" "$T/lib2/k/Bin/Win64"; echo exe > "$T/lib2/k/Bin/Win64/KingdomCome.exe"; run "$PKG/Install-Linux-SteamDeck.sh" "$T/lib2/k"
check "a folder that is not the game: error, the Steam copy stays as it is" '[ $RC = 1 ] && [ ! -e "$B/KCDGrassWater.asi" ]'

echo "31. launch options that are already there (table shared with the CPU Performance Patch)"
python3 -I - "$(dirname "$0")/launch_option.py" <<'P' > "$T/out"
import importlib.util, sys
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location("lo", sys.argv[1]); lo = importlib.util.module_from_spec(spec); spec.loader.exec_module(lo)
W, V = "WINEDLLOVERRIDES=", '"version=n,b"'
T = [  # before, after, state, after removing it again
    ("", W + V + " %command%", "added", ""),
    ("-devmode", W + V + " %command% -devmode", "added", "-devmode"),
    ("gamemoderun %command% -x", W + V + " gamemoderun %command% -x", "added", "gamemoderun %command% -x"),
    (W + V + " %command%", None, "already", ""),
    (W + "version=n,b %command%", None, "already", ""),
    (W + "'dxgi=n;version=native' %command%", None, "already", W + "'dxgi=n;version=native' %command%"),
    (W + '"dinput8,version=n,b" %command%', None, "already", W + '"dinput8,version=n,b" %command%'),
    (W + '"dinput8=n,b" mangohud %command%', W + '"dinput8=n,b;version=n,b" mangohud %command%', "added", W + '"dinput8=n,b" mangohud %command%'),
    (W + '"version=b" %command%', None, "other", W + '"version=b" %command%'),
    (W + V, W + V + " %command%", "added", ""),
    (W + '"dinput8=n,b" -devmode', W + '"dinput8=n,b;version=n,b" %command% -devmode', "added", W + '"dinput8=n,b" %command% -devmode'),
    (W + '"dinput8=n,b;version=n,b" ' + W + '"dxgi=n,b" %command%', W + '"dinput8=n,b;version=n,b" ' + W + '"dxgi=n,b;version=n,b" %command%', "added", W + '"dinput8=n,b" ' + W + '"dxgi=n,b" %command%'),
    (W + 'dinput8="n,b" %command%', None, "odd", W + 'dinput8="n,b" %command%'),
    ('bash -c "export ' + W + 'dxgi=n,b && exec %command%"', None, "odd", 'bash -c "export ' + W + 'dxgi=n,b && exec %command%"'),
    ('env "' + W + 'dxgi=n,b;version=n,b" %command%', None, "already", 'env "' + W + 'dxgi=n,b;version=n,b" %command%'),
    ('env "' + W + 'dxgi=n,b" %command% version=b', None, "odd", 'env "' + W + 'dxgi=n,b" %command% version=b'),
    ('env "' + W + 'version=b" %command%', None, "other", 'env "' + W + 'version=b" %command%'),
    ("A='x\"y' " + W + '"dxgi=n" %command%', "A='x\"y' " + W + '"dxgi=n;version=n,b" %command%', "added", "A='x\"y' " + W + '"dxgi=n" %command%'),
    ("%command% " + W + V, W + V + " %command% " + W + V, "added", W + V),
]
bad = 0
for before, after, state, back in T:
    new, st = lo.add_value(before); want = before if after is None else after
    rem = lo.remove_value(new); again = lo.add_value(new)
    good = new == want and st == state and rem == back and (state in ("other", "odd") or again == (new, "already"))
    bad += not good
    print("ok  " if good else "BAD ", repr(before), "->", repr(new), st, "->", repr(rem))
for before, want in ((W + '"version=b" %command%', W + V + " %command%"), (W + '"a,version=b;x=n" %command%', W + '"x=n;a=b;version=n,b" %command%')):
    new = lo.add_value(before, True)[0]; good = new == want; bad += not good; print("ok  " if good else "BAD ", "suggest", repr(before), "->", repr(new))
print("table bad:", bad)
P
check "table of launch options" 'grep -qx "table bad: 0" "$T/out"'
setup; python3 -I - "$LC1" <<'P'
import sys
b = open(sys.argv[1], "rb").read(); i = b.index(b'"-novid'); open(sys.argv[1], "wb").write(b[:i + 1] + b"\xfc " + b[i + 1:])
P
run "$PKG/Install-Linux-SteamDeck.sh"; check "a damaged letter elsewhere in the file: still set, letter kept" 'grep -qa "version=n,b" "$LC1" && LC_ALL=C grep -qa "$(printf "\"\\374 -novid")" "$LC1"'

echo "32. uninstall while a plugin remains in a folder below"
for d in plugins/Other scripts update/a/b Scripts PlugIns/x; do
  setup; run "$PKG/Install-Linux-SteamDeck.sh"; mkdir -p "$B/$d"; echo p > "$B/$d/Other.asi"; run "$PKG/Uninstall-Linux-SteamDeck.sh"
  check "$d: loader kept" '[ $RC = 0 ] && [ -f "$B/version.dll" ] && [ ! -e "$B/KCDGrassWater.asi" ]'
done

if [ "$(id -u)" != 0 ]; then
  setup; run "$PKG/Install-Linux-SteamDeck.sh"; mkdir -p "$B/plugins/x"; chmod 000 "$B/plugins/x"; run "$PKG/Uninstall-Linux-SteamDeck.sh"; chmod 755 "$B/plugins/x"
  check "a plugin folder that cannot be read: loader kept" '[ $RC = 0 ] && [ -f "$B/version.dll" ] && [ "$(regline)" = 1 ]'
fi

copy2() {  # a second Steam (Flatpak) with its own copy of the game
  S2=$H/.var/app/com.valvesoftware.Steam/.local/share/Steam; G2=$S2/steamapps/common/KingdomComeDeliverance; B2=$G2/Bin/Win64; mkdir -p "$B2"; echo exe > "$B2/KingdomCome.exe"
}
echo "33. two copies of the game in Steam"
setup; copy2; run "$PKG/Install-Linux-SteamDeck.sh" "$GAME"; run "$PKG/Install-Linux-SteamDeck.sh" "$G2"; run "$GAME/30FPSGrassWaterFix-Uninstall.sh"
check "uninstall from one: the settings stay for the other" '[ $RC = 0 ] && [ ! -e "$B/version.dll" ] && [ -f "$B2/version.dll" ] && [ "$(regline)" = 1 ] && [ "$(lo "$LC1")" = "$WANT" ]'
run "$G2/30FPSGrassWaterFix-Uninstall.sh"
check "then from the other: settings gone too" '[ $RC = 0 ] && [ ! -e "$B2/version.dll" ] && cmp -s "$REG" "$T/fake/reg.orig" && cmp -s "$LC1" "$T/fake/lc1.orig"'
setup; copy2; run "$PKG/Install-Linux-SteamDeck.sh" "$GAME"; run "$PKG/Install-Linux-SteamDeck.sh" "$G2"; rm "$B/KingdomCome.exe"; run "$GAME/30FPSGrassWaterFix-Uninstall.sh"
check "uninstaller in a folder without the game: error, the other copy stays as it is" '[ $RC = 1 ] && [ -f "$B2/KCDGrassWater.asi" ] && [ -f "$B2/version.dll" ] && [ -f "$G2/30FPSGrassWaterFix-Uninstall.sh" ]'

setup; run "$PKG/Install-Linux-SteamDeck.sh"
printf '"libraryfolders"\n{\n\t"0"\n\t{\n\t\t"path"\t\t"%s"\n\t}\n\t"1"\n\t{\n\t\t"path"\t\t"%s"\n\t\t"apps"\n\t\t{\n\t\t\t"379430"\t\t"1"\n\t\t}\n\t}\n\t"2"\n\t{\n\t\t"path"\t\t"%s"\n\t\t"apps"\n\t\t{\n\t\t\t"%s"\t\t"1"\n\t\t}\n\t}\n}\n' "$ST" "$L2" "$T/sdcard" 379430 > "$ST/steamapps/libraryfolders.vdf"
run "$PKG/Uninstall-Linux-SteamDeck.sh"
check "the game is also on a drive that is not connected: loader removed, Steam settings stay" '[ $RC = 0 ] && [ ! -e "$B/version.dll" ] && [ "$(regline)" = 1 ] && grep -q "drive that is not connected" "$T/out" && grep -qF "$T/sdcard" "$T/out"'
setup; run "$PKG/Install-Linux-SteamDeck.sh"; sed -i 's|^}$|\t"2"\n\t{\n\t\t"path"\t\t"/nowhere/sdcard"\n\t\t"apps"\n\t\t{\n\t\t\t"220"\t\t"1"\n\t\t}\n\t}\n}|' "$ST/steamapps/libraryfolders.vdf"
run "$PKG/Uninstall-Linux-SteamDeck.sh"
check "a drive that is not connected without the game on it changes nothing: Steam settings removed" '[ $RC = 0 ] && grep -q nowhere "$ST/steamapps/libraryfolders.vdf" && [ "$(regline)" = 0 ]'
echo "34. files that are links into another place"
setup; echo mine > "$T/lib2/a"; echo mine > "$T/lib2/b"; ln "$T/lib2/a" "$B/KCDGrassWater.asi"; run "$PKG/Install-Linux-SteamDeck.sh"; R1=$RC; ln -sf "$T/lib2/b" "$B/KCDGrassWater.asi"; run "$PKG/Install-Linux-SteamDeck.sh"
check "the other place is not changed" '[ $R1 = 0 ] && [ $RC = 0 ] && [ "$(cat "$T/lib2/a" "$T/lib2/b" | tr -d "\n")" = minemine ] && [ ! -L "$B/KCDGrassWater.asi" ]'

setup; for f in c d; do echo mine > "$T/lib2/$f"; done; ln -s "$T/lib2/c" "$B/Ultimate-ASI-Loader-LICENSE.txt"; ln "$T/lib2/d" "$GAME/30FPSGrassWaterFix-Uninstall.sh"; ln -s "$T/lib2/gone" "$B/version.dll"; run "$PKG/Install-Linux-SteamDeck.sh"
check "licence, uninstaller and a loader link to a missing file: replaced, the other place is not changed" '[ $RC = 0 ] && [ "$(cat "$T/lib2/c" "$T/lib2/d" | tr -d "\n")" = minemine ] && [ ! -e "$T/lib2/gone" ] && [ ! -L "$B/version.dll" ] && [ -f "$B/version.dll" ] && [ "$(wc -c < "$GAME/30FPSGrassWaterFix-Uninstall.sh")" -gt 1000 ]'

echo "35. last line next to Native DLSS Support"
setup; echo d > "$B/KCDDLSS.asi"; run "$PKG/Install-Linux-SteamDeck.sh"; cp "$T/out" "$T/fake/o1"; run "$GAME/30FPSGrassWaterFix-Uninstall.sh"
check "no wrong promises" 'grep -q "whether this mod or Native DLSS Support does it" "$T/fake/o1" && ! grep -q "ripple fix applied" "$T/fake/o1" && ! grep -q "back to its original" "$T/out"'

echo
echo "passed $PASS, failed $FAIL"
[ $FAIL = 0 ]
