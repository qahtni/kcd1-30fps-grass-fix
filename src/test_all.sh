#!/usr/bin/env bash
# All offline cases of the plugin (Wine, about half a minute, four at a time; the game is not started).
# usage: test_all.sh WHGame.dll WORK_DIR [DIR_WITH_OLD_PLUGINS]
#   WORK_DIR  scratch folder, needs 400 MB; the altered DLLs of test_variants.py go there (PYTHON=... with capstone and pefile)
#   the third folder holds KCDGrassFix.asi and KCDWater.asi of release 1.1.0: the cases "old plugins still there" need them
set -u
DLL=$(realpath "$1"); W=$(realpath "$2"); OLD=${3:+$(realpath "$3")}; cd "$(dirname "$0")"; export OUT=$PWD/out W WINEDEBUG=-all
gcc -O1 -DTEST -o "$W/test_cave" test_cave.c cave.S -lm && "$W/test_cave" > "$W/test_cave.txt" || { echo "FAIL: the new grass code"; cat "$W/test_cave.txt"; exit 1; }
echo "ok   grass code: $(grep arithmetic "$W/test_cave.txt")"
x86_64-w64-mingw32-gcc -O1 -Wall -static -o "$W/test_files.exe" test_files.c && (cd "$W" && wine test_files.exe) || { echo "FAIL: settings files"; exit 1; }
"${PYTHON:-python3}" -I test_variants.py "$DLL" "$W" || exit 1
one() {  # NAME ORDER VARIANT WANT PLUGIN... ; every case has its own folder, so its own logs
  local n=$1 o=$2 v=$3 want=$4 d a=(); shift 4; d=$W/case-$n; mkdir -p "$d"; rm -f "$d"/*.log
  for p in "$@"; do cp "$p" "$d/"; a+=("Z:$d/$(basename "$p")"); done   # full path: Wine looks next to test_asi.exe first
  if (cd "$d" && timeout 60 wine "$OUT/test_asi.exe" "$o" "Z:$W/$v/WHGame.dll" "$want" "${a[@]}") > "$d/out.txt" 2>&1; then echo "ok   $n: $(grep -a 'ripples done' "$d/out.txt" | tr -d '\r')"
  else echo "FAIL $n (see $d)"; grep -a FAIL "$d/out.txt"; fi
}
export -f one
N=$OUT/KCDGrassWater.asi
{
  for o in wh-first asi-first; do
    for v in stock moved offsets; do echo "$v-$o $o $v both $N"; done
    for v in nograss twice after taken; do echo "$v-$o $o $v water $N"; done; for v in nowater badaddr; do echo "$v-$o $o $v grass $N"; done
    [ -n "$OLD" ] && echo "old-before-$o $o stock both $OLD/KCDGrassFix.asi $OLD/KCDWater.asi $N" && echo "old-after-$o $o stock both $N $OLD/KCDGrassFix.asi $OLD/KCDWater.asi"
    cp "$N" "$W/Second.asi"; echo "two-new-$o $o stock both $N $W/Second.asi"
  done
} | xargs -P 4 -L 1 bash -c 'one "$@"' _ | sort | tee "$W/result.txt"
echo "passed $(grep -c '^ok' "$W/result.txt"), failed $(grep -c '^FAIL ' "$W/result.txt")"; ! grep -q '^FAIL ' "$W/result.txt"
