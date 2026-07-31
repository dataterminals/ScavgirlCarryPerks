#!/usr/bin/env bash
# DIAGNOSTIC A/B build — proves WHERE a carry graft has to attach to render in-game.
#
# Two paks, IDENTICAL carry content (Pack Mule rig chain + Shaman Carry Capacity line),
# differing in ONE variable — the attach point:
#   DEEP : graft on SD_Skill_ScavGirl_RIG04_AllowUse  (current shipped approach)
#   ROOT : graft on SD_Skill_EarlyAccess_ScavGirl_ROOT (proposed fix)
# Each grafts ChildSkills += [ OldMan_RIG03 (Pack Mule), Shaman_PackMule_v1 (Carry Capacity v1) ].
#
# Expectation to confirm in-game (install ONE at a time, NO other skill-tree mods present):
#   DEEP -> no new nodes appear on ScavGirl's tree.
#   ROOT -> a Pack Mule/Heavy Container rig branch AND a Carry Capacity v1-4 branch appear,
#           with NO duplicate "Equipment Runner" node.
set -euo pipefail
export MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*'   # stop Git-Bash mangling the /Game/... args

REPO="${REPO:-H:/Github Repositories/ScavgirlCarryPerks}"
GAME_PAKS="${GAME_PAKS:-H:/SteamLibrary/steamapps/common/The Forever Winter/Windows/ForeverWinter/Content/Paks}"
AES="0x84B2244BE0AF90C22976D739FA0665569219F4CEA119CEA37C81F2D9ABEE4795"
RETOC="${RETOC:-H:/Github Repositories/AllWeaponsUnlockableFix/tools/retoc/retoc.exe}"
USMAP="${USMAP:-H:/Github Repositories/forever-winter-datamine/datamine/mappings/ForeverWinter-5.4.2.usmap}"
SPDLL="$REPO/tools/skillpatch/bin/Release/net8.0/skillpatch.dll"

RIG_REL="ForeverWinter/Content/FW/Player/Skills/ActiveCharacters/ScavGirl/SkillData/Rigs"
ROOT_REL="ForeverWinter/Content/FW/Player/Skills/EarlyAccessTrees/ScavGirl"
OLDMAN_RIG03="/Game/FW/Player/Skills/ActiveCharacters/OldMan/SkillData/Rigs/SD_Skill_OldMan_RIG03_AllowUse"
SHAMAN_PM1="/Game/FW/Player/Skills/ActiveCharacters/Shaman/SkillData/PackMule/SD_Skill_Shaman_PackMule_v1"
CHILDREN=( "$OLDMAN_RIG03|SD_Skill_OldMan_RIG03_AllowUse" "$SHAMAN_PM1|SD_Skill_Shaman_PackMule_v1" )

OUT="$REPO/work/diagnostic"
LEG="$REPO/work/diag-legacy"

echo "[1/6] build skillpatch"
dotnet build -c Release -v q --nologo "$REPO/tools/skillpatch/skillpatch.csproj" >/dev/null

echo "[2/6] to-legacy extract base RIG04 + ROOT"
rm -rf "$LEG"; mkdir -p "$LEG"
"$RETOC" -a "$AES" to-legacy --version UE5_4 -f "SD_Skill_ScavGirl_RIG04_AllowUse"    "$GAME_PAKS" "$LEG" >/dev/null 2>&1
"$RETOC" -a "$AES" to-legacy --version UE5_4 -f "SD_Skill_EarlyAccess_ScavGirl_ROOT" "$GAME_PAKS" "$LEG" >/dev/null 2>&1
RIG_SRC="$LEG/$RIG_REL/SD_Skill_ScavGirl_RIG04_AllowUse.uasset"
ROOT_SRC="$LEG/$ROOT_REL/SD_Skill_EarlyAccess_ScavGirl_ROOT.uasset"
ls -la "$RIG_SRC" "$ROOT_SRC"

echo "[3/6] skillpatch add -> DEEP (RIG04) and ROOT"
rm -rf "$REPO/work/diag-deep" "$REPO/work/diag-root"
mkdir -p "$REPO/work/diag-deep/$RIG_REL" "$REPO/work/diag-root/$ROOT_REL"
dotnet "$SPDLL" add "$RIG_SRC"  "$USMAP" "$REPO/work/diag-deep/$RIG_REL/SD_Skill_ScavGirl_RIG04_AllowUse.uasset"    "${CHILDREN[@]}"
dotnet "$SPDLL" add "$ROOT_SRC" "$USMAP" "$REPO/work/diag-root/$ROOT_REL/SD_Skill_EarlyAccess_ScavGirl_ROOT.uasset" "${CHILDREN[@]}"
cp "$LEG/scriptobjects.bin" "$REPO/work/diag-deep/"
cp "$LEG/scriptobjects.bin" "$REPO/work/diag-root/"

echo "[4/6] pre-cook inspect (confirm ChildSkills + imports are real, not mangled)"
echo "--- DEEP RIG04 ---"; dotnet "$SPDLL" inspect "$REPO/work/diag-deep/$RIG_REL/SD_Skill_ScavGirl_RIG04_AllowUse.uasset" "$USMAP"
echo "--- ROOT ---";       dotnet "$SPDLL" inspect "$REPO/work/diag-root/$ROOT_REL/SD_Skill_EarlyAccess_ScavGirl_ROOT.uasset" "$USMAP"

echo "[5/6] to-zen -> paks"
rm -rf "$OUT"; mkdir -p "$OUT/ScavGirlCarry_DEEP" "$OUT/ScavGirlCarry_ROOT"
"$RETOC" to-zen --version UE5_4 "$REPO/work/diag-deep" "$OUT/ScavGirlCarry_DEEP/ScavGirlCarry_DEEP_P.utoc" >/dev/null 2>&1
"$RETOC" to-zen --version UE5_4 "$REPO/work/diag-root" "$OUT/ScavGirlCarry_ROOT/ScavGirlCarry_ROOT_P.utoc" >/dev/null 2>&1

echo "[6/6] verify"
"$RETOC" verify "$OUT/ScavGirlCarry_DEEP/ScavGirlCarry_DEEP_P.utoc"
"$RETOC" verify "$OUT/ScavGirlCarry_ROOT/ScavGirlCarry_ROOT_P.utoc"
echo "DONE -> $OUT"
find "$OUT" -type f
