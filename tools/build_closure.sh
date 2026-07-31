#!/usr/bin/env bash
# CLOSURE build — the candidate fix for "Carry Capacity reverts when you enter a location"
# (Nexus report 2026-07-24, 4ce0f5pades; corroborated by others: the RIGS work, only the weight
# line reverts).
#
# WHY: build_root.sh ships ONE package (ScavGirl's ROOT) whose import table reaches exactly one
# hop — SD_Skill_Shaman_PackMule_v1 and no further. v2..v4 are referenced from v1's package, and
# the GEs that actually move RigWeightCapacityModifier are a soft asset path inside those, i.e.
# TWO hops out from anything we ship. Buying in the hub does an explicit synchronous load of that
# soft ref (weight goes up); the level transition re-applies from what is resident, finds nothing,
# and the weight snaps back. Vanilla Shaman does not have this problem because her tree was cooked
# with the whole closure reachable.
#
# FIX: package the borrowed subtree WITH us — unmodified copies of the 4 Shaman PackMule nodes and
# the 4 BagMan GEs they point at — so the container carries the full closure instead of dangling
# imports.
#
# SCOPE: Unbalanced only. The rigs are reported working and their effects are Global GEs, so the
# Balanced variant is left exactly as build_root.sh ships it — no new override surface for a part
# that is not broken.
#
# TRADE-OFF: we now OVERRIDE those 8 assets rather than only referencing them. The copies are
# byte-identical to the game's, so the override is inert, but it does mean this pak conflicts with
# any other mod touching Shaman's PackMule line or BagMan's PackMule GEs.
#
# NOT YET GAME-VERIFIED. retoc verify is not proof — Session 1 taught us that. Build, deploy
# alongside the current Unbalanced, A/B in-game.
set -euo pipefail
export MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*'

REPO="${REPO:-H:/Github Repositories/ScavgirlCarryPerks}"
GAME_PAKS="${GAME_PAKS:-H:/SteamLibrary/steamapps/common/The Forever Winter/Windows/ForeverWinter/Content/Paks}"
AES="0x84B2244BE0AF90C22976D739FA0665569219F4CEA119CEA37C81F2D9ABEE4795"
RETOC="${RETOC:-H:/Github Repositories/AllWeaponsUnlockableFix/tools/retoc/retoc.exe}"
USMAP="${USMAP:-H:/Github Repositories/forever-winter-datamine/datamine/mappings/ForeverWinter-5.4.2.usmap}"
SPDLL="$REPO/tools/skillpatch/bin/Release/net8.0/skillpatch.dll"

CONTENT="ForeverWinter/Content/FW/Player/Skills"
ROOT_REL="$CONTENT/EarlyAccessTrees/ScavGirl"
ROOT_NAME="SD_Skill_EarlyAccess_ScavGirl_ROOT"
SHAMAN_REL="$CONTENT/ActiveCharacters/Shaman/SkillData/PackMule"
BAGMAN_REL="$CONTENT/ActiveCharacters/BagMan/SkillData/PackMule"

OLDMAN_RIG03="/Game/FW/Player/Skills/ActiveCharacters/OldMan/SkillData/Rigs/SD_Skill_OldMan_RIG03_AllowUse"
SHAMAN_PM1="/Game/FW/Player/Skills/ActiveCharacters/Shaman/SkillData/PackMule/SD_Skill_Shaman_PackMule_v1"

LEG="$REPO/work/closure-legacy"     # base ROOT extraction
PMLEG="$REPO/work/closure-pm"       # PackMule subtree extraction
STAGE="$REPO/work/closure-stage"    # what gets packed
OUT="$REPO/work/closure-build"

echo "[1/6] build skillpatch"
dotnet build -c Release -v q --nologo "$REPO/tools/skillpatch/skillpatch.csproj" >/dev/null

echo "[2/6] extract base ScavGirl ROOT + the PackMule subtree"
rm -rf "$LEG" "$PMLEG" "$STAGE" "$OUT"; mkdir -p "$LEG" "$PMLEG"
"$RETOC" -a "$AES" to-legacy --version UE5_4 -f "$ROOT_NAME" "$GAME_PAKS" "$LEG"  >/dev/null 2>&1
"$RETOC" -a "$AES" to-legacy --version UE5_4 -f "PackMule"   "$GAME_PAKS" "$PMLEG" >/dev/null 2>&1

echo "[3/6] patch ROOT (+= OldMan_RIG03, Shaman_PackMule_v1)"
mkdir -p "$STAGE/$ROOT_REL"
dotnet "$SPDLL" add "$LEG/$ROOT_REL/$ROOT_NAME.uasset" "$USMAP" "$STAGE/$ROOT_REL/$ROOT_NAME.uasset" \
  "$OLDMAN_RIG03|SD_Skill_OldMan_RIG03_AllowUse" \
  "$SHAMAN_PM1|SD_Skill_Shaman_PackMule_v1"

echo "[4/6] stage the closure — 4 Shaman nodes + the 4 BagMan GEs they resolve to"
mkdir -p "$STAGE/$SHAMAN_REL" "$STAGE/$BAGMAN_REL"
for v in 1 2 3 4; do
  for ext in uasset uexp; do
    cp "$PMLEG/$SHAMAN_REL/SD_Skill_Shaman_PackMule_v$v.$ext" "$STAGE/$SHAMAN_REL/" 2>/dev/null || true
    cp "$PMLEG/$BAGMAN_REL/GE_Skill_BagMan_PackMule_v$v.$ext" "$STAGE/$BAGMAN_REL/" 2>/dev/null || true
  done
done
cp "$LEG/scriptobjects.bin" "$STAGE/"
staged=$(find "$STAGE" -name '*.uasset' | wc -l)
echo "      staged $staged .uasset (expect 9: 1 ROOT + 4 SD + 4 GE)"
[ "$staged" -eq 9 ] || { echo "!! expected 9 assets, got $staged — closure incomplete, aborting"; exit 1; }

echo "[5/6] to-zen"
mkdir -p "$OUT/ScavgirlCarryPerks-Unbalanced-Closure"
"$RETOC" to-zen --version UE5_4 "$STAGE" \
  "$OUT/ScavgirlCarryPerks-Unbalanced-Closure/ScavGirlCarryPerks_UnbClosure_P.utoc" >/dev/null 2>&1

echo "[6/6] verify + prove the closure is really in the container"
"$RETOC" verify "$OUT/ScavgirlCarryPerks-Unbalanced-Closure/ScavGirlCarryPerks_UnbClosure_P.utoc"
echo "--- container packages ---"
"$RETOC" info "$OUT/ScavgirlCarryPerks-Unbalanced-Closure/ScavGirlCarryPerks_UnbClosure_P.utoc" | grep -E 'packages|chunks'
echo "--- patched ROOT ---"
dotnet "$SPDLL" inspect "$STAGE/$ROOT_REL/$ROOT_NAME.uasset" "$USMAP"
echo "DONE -> $OUT"
