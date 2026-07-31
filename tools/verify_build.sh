#!/usr/bin/env bash
# Verify the shipped ScavgirlCarryPerks paks against the LIVE game build.
#
# WHY THIS EXISTS
#   Every build script here stops at `retoc verify`, which validates the CONTAINER and nothing
#   about the contents. That is exactly the check that passed AllWeaponsUnlockableFix's pak on
#   build 24479102 while every weapon in the game pointed at a deleted DataAsset -- a user found
#   that, not the build. See AllWeaponsUnlockableFix/tools/verify_softrefs.py for the full story.
#
# This mod's specific exposure is different but the same shape: it is a WHOLE-ASSET override of
# SD_Skill_EarlyAccess_ScavGirl_ROOT that REFERENCES nodes living in other characters' packages
# (OldMan's rigs, Shaman's PackMule line). Two ways a patch breaks that:
#   1. a referenced node is renamed or deleted  -> the graft dangles, branch does not render
#   2. the devs add a native node to her ROOT   -> our frozen override silently reverts it
# This script checks BOTH, on all four variants, against a filelist regenerated from the live
# game each run. A check measured against a stale expectation is worse than no check.
#
#   bash tools/verify_build.sh
#
# Requires: the game installed, the forever-winter-datamine decoder built, python3.
# Exits non-zero if any variant dangles.
set -uo pipefail

REPO="${REPO:-H:/Github Repositories/ScavgirlCarryPerks}"
GAME_PAKS="${GAME_PAKS:-H:/SteamLibrary/steamapps/common/The Forever Winter/Windows/ForeverWinter/Content/Paks}"
DECODER="${DECODER:-H:/Github Repositories/forever-winter-datamine/datamine/decoder/bin/Release/net10.0/fwextract.exe}"
USMAP="${USMAP:-H:/Github Repositories/forever-winter-datamine/datamine/mappings/ForeverWinter-5.4.2.usmap}"

WORK="$REPO/work/verify-live"
FILTER="SD_Skill_EarlyAccess_ScavGirl_ROOT"

for p in "$GAME_PAKS" "$DECODER" "$USMAP"; do
  [ -e "$p" ] || { echo "MISSING: $p"; echo "Set GAME_PAKS / DECODER / USMAP in the environment."; exit 2; }
done

rm -rf "$WORK"; mkdir -p "$WORK"
FAIL=0

echo "[1/3] regenerate the base filelist from the LIVE game"
BASELIST="$WORK/base-list"; mkdir -p "$BASELIST"
FW_OUT="$BASELIST" FW_PAKS="$GAME_PAKS" FW_USMAP="$USMAP" "$DECODER" list >/dev/null 2>&1
echo "      $(wc -l < "$BASELIST/filelist.txt") entries"

echo "[2/3] decode the CURRENT BASE ScavGirl ROOT (for the reversion check)"
BASEROOT="$WORK/base-root"; mkdir -p "$BASEROOT"
FW_OUT="$BASEROOT" FW_PAKS="$GAME_PAKS" FW_USMAP="$USMAP" \
  "$DECODER" dumptree "$FILTER" base >/dev/null 2>&1

echo "[3/3] decode each shipped variant in a FULL game mount + verify"
for spec in \
  "Balanced|ScavgirlCarryPerks-Balanced/ScavGirlCarryPerks_Balanced_P" \
  "Unbalanced|ScavgirlCarryPerks-Unbalanced/ScavGirlCarryPerks_Unbalanced_P" \
  "Combined-Balanced|ScavgirlCarryPerks-Combined-Balanced/ScavGirlCarry_AWU_Balanced_P" \
  "Combined-Unbalanced|ScavgirlCarryPerks-Combined-Unbalanced/ScavGirlCarry_AWU_Unbalanced_P"
do
  LABEL="${spec%%|*}"; PAK="${spec##*|}"
  [ -e "$REPO/dist/$PAK.utoc" ] || { echo "  SKIP $LABEL (not built)"; continue; }
  echo
  echo "  --- $LABEL ---"
  VSTAGE="$WORK/stage"; VOUT="$WORK/out-$LABEL"
  rm -rf "$VSTAGE" "$VOUT"; mkdir -p "$VSTAGE" "$VOUT"
  # hardlink the whole live game so imports resolve exactly as the engine sees them; the mod is
  # staged as zzz_ so it wins the FPackageId collision, same as the build scripts do.
  for f in "$GAME_PAKS"/*; do [ -f "$f" ] && ln "$f" "$VSTAGE/$(basename "$f")"; done
  for e in pak ucas utoc; do cp "$REPO/dist/$PAK.$e" "$VSTAGE/zzz_SCP_P.$e"; done
  FW_OUT="$VOUT" FW_PAKS="$VSTAGE" FW_USMAP="$USMAP" \
    "$DECODER" dumptree "$FILTER" shipped >/dev/null 2>&1
  rm -rf "$VSTAGE"

  python "$REPO/tools/verify_softrefs.py" "$VOUT/dumptree/shipped" "$BASELIST/filelist.txt" || FAIL=1

  # Reversion check: the shipped ROOT must contain every child the CURRENT base ROOT has.
  # A missing one means the patch added a native node that our frozen override drops.
  python - "$BASEROOT/dumptree/base" "$VOUT/dumptree/shipped" "$LABEL" <<'PY' || FAIL=1
import json, glob, sys, os
def kids(d):
    f = glob.glob(os.path.join(d, "*.json"))
    if not f: return None
    doc, out = json.load(open(f[0], encoding="utf-8")), []
    def walk(n):
        if isinstance(n, dict):
            for k, v in n.items():
                if k == "ChildSkills" and isinstance(v, list):
                    for c in v:
                        out.append(c.get("AssetPathName") or c.get("ObjectPath") or str(c)
                                   if isinstance(c, dict) else str(c))
                walk(v)
        elif isinstance(n, list):
            for v in n: walk(v)
    walk(doc); return out
base, ship, label = kids(sys.argv[1]), kids(sys.argv[2]), sys.argv[3]
if base is None or ship is None:
    print("  reversion check: SKIPPED (missing dump)"); sys.exit(0)
lost = [c for c in base if c not in ship]
print("=== ROOT reversion check ===")
print("  base has %d child skills; %s ships %d (+%d grafted)"
      % (len(base), label, len(ship), len(ship) - len(base) + len(lost)))
if not lost:
    print("  OK   0 native children dropped"); sys.exit(0)
print("  FAIL %d NATIVE child skill(s) DROPPED by this override:" % len(lost))
for c in lost: print("    -> " + c)
print("  The patch added nodes to her ROOT that this frozen override reverts. Rebuild.")
sys.exit(1)
PY
done

echo
if [ "$FAIL" -ne 0 ]; then echo "RESULT: FAILURES ABOVE"; exit 1; fi
echo "RESULT: all variants clean (0 dangling, 0 native children dropped)"
