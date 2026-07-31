#!/usr/bin/env bash
# Build the two ScavgirlCarryPerks paks (Balanced + Unbalanced) for The Forever Winter.
#
# WHAT IT DOES: overrides ONE base asset — SD_Skill_ScavGirl_RIG04_AllowUse (ScavGirl's top
# native rig node, "Equipment Gunrunner Rig", which vanilla dead-ends) — by giving it a
# ChildSkills array that chains into OldMan's Pack Mule line:
#   Balanced   : ChildSkills = [ OldMan_RIG03 ]                       (Pack Mule -> Heavy Container rigs)
#   Unbalanced : ChildSkills = [ OldMan_RIG03, Shaman_PackMule_v1 ]   (+ Shaman's Carry Capacity weight line)
#
# WHY THIS SHAPE: extending her NATIVE line (rather than grafting OldMan's whole RIG01->04 chain,
# as the old "All Weapons Unlockable" bug did) avoids duplicating the "Equipment Runner" node she
# already owns. Rig skills grant GLOBAL tags (PlayerSkill.Global.Rig.*), so reusing OldMan's
# nodes from her tree still unlocks the real rigs. Because we edit RIG04 (not the ROOT that AWU
# overrides), this mod COEXISTS with All Weapons Unlockable.
#
# Requires: retoc, the game installed, .NET 8 SDK (skillpatch), the forever-winter-datamine usmap.
# Adjust the paths below for your machine. Re-run after a patch that changes ScavGirl's rig line.
set -euo pipefail
export MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*'   # stop Git-Bash mangling the /Game/... args

REPO="${REPO:-H:/Github Repositories/ScavgirlCarryPerks}"
GAME_PAKS="${GAME_PAKS:-H:/SteamLibrary/steamapps/common/The Forever Winter/Windows/ForeverWinter/Content/Paks}"
AES="0x84B2244BE0AF90C22976D739FA0665569219F4CEA119CEA37C81F2D9ABEE4795"
RETOC="${RETOC:-H:/Github Repositories/AllWeaponsUnlockableFix/tools/retoc/retoc.exe}"
USMAP="${USMAP:-H:/Github Repositories/forever-winter-datamine/datamine/mappings/ForeverWinter-5.4.2.usmap}"

REL="ForeverWinter/Content/FW/Player/Skills/ActiveCharacters/ScavGirl/SkillData/Rigs"
OLDMAN_RIG03="/Game/FW/Player/Skills/ActiveCharacters/OldMan/SkillData/Rigs/SD_Skill_OldMan_RIG03_AllowUse"
SHAMAN_PM1="/Game/FW/Player/Skills/ActiveCharacters/Shaman/SkillData/PackMule/SD_Skill_Shaman_PackMule_v1"
SPDLL="$REPO/tools/skillpatch/bin/Release/net8.0/skillpatch.dll"

echo "[1/5] build skillpatch (UAssetAPI add/remove/inspect tool)"
dotnet build -c Release -v q --nologo "$REPO/tools/skillpatch/skillpatch.csproj" >/dev/null

echo "[2/5] to-legacy extract base ScavGirl RIG04 (the node we extend)"
rm -rf "$REPO/work/legacy"; mkdir -p "$REPO/work/legacy"
"$RETOC" -a "$AES" to-legacy --version UE5_4 -f "SD_Skill_ScavGirl_RIG04_AllowUse" "$GAME_PAKS" "$REPO/work/legacy" >/dev/null 2>&1
SRC="$REPO/work/legacy/$REL/SD_Skill_ScavGirl_RIG04_AllowUse.uasset"

echo "[3/5] skillpatch add -> Balanced + Unbalanced RIG04"
rm -rf "$REPO/work/build-bal" "$REPO/work/build-unb"
mkdir -p "$REPO/work/build-bal/$REL" "$REPO/work/build-unb/$REL"
dotnet "$SPDLL" add "$SRC" "$USMAP" "$REPO/work/build-bal/$REL/SD_Skill_ScavGirl_RIG04_AllowUse.uasset" \
  "$OLDMAN_RIG03|SD_Skill_OldMan_RIG03_AllowUse"
dotnet "$SPDLL" add "$SRC" "$USMAP" "$REPO/work/build-unb/$REL/SD_Skill_ScavGirl_RIG04_AllowUse.uasset" \
  "$OLDMAN_RIG03|SD_Skill_OldMan_RIG03_AllowUse" \
  "$SHAMAN_PM1|SD_Skill_Shaman_PackMule_v1"
cp "$REPO/work/legacy/scriptobjects.bin" "$REPO/work/build-bal/"
cp "$REPO/work/legacy/scriptobjects.bin" "$REPO/work/build-unb/"

echo "[4/5] to-zen -> paks"
mkdir -p "$REPO/dist/ScavgirlCarryPerks-Balanced" "$REPO/dist/ScavgirlCarryPerks-Unbalanced"
"$RETOC" to-zen --version UE5_4 "$REPO/work/build-bal" "$REPO/dist/ScavgirlCarryPerks-Balanced/ScavGirlCarryPerks_Balanced_P.utoc" >/dev/null 2>&1
"$RETOC" to-zen --version UE5_4 "$REPO/work/build-unb" "$REPO/dist/ScavgirlCarryPerks-Unbalanced/ScavGirlCarryPerks_Unbalanced_P.utoc" >/dev/null 2>&1

echo "[5/5] verify"
"$RETOC" verify "$REPO/dist/ScavgirlCarryPerks-Balanced/ScavGirlCarryPerks_Balanced_P.utoc"
"$RETOC" verify "$REPO/dist/ScavgirlCarryPerks-Unbalanced/ScavGirlCarryPerks_Unbalanced_P.utoc"
echo "DONE -> $REPO/dist"
