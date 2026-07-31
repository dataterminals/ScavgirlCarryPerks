#!/usr/bin/env bash
# FINAL build — ScavGirl Carry Perks as a ROOT graft (the approach proven in-game 2026-07-23).
# Overrides ScavGirl's skill-tree ROOT (SD_Skill_EarlyAccess_ScavGirl_ROOT), appending carry
# skills as new root branches. Renders full chains (Pack Mule->Heavy Container; Carry Capacity
# v1..v4), no collision, no duplicate Equipment Runner. Only REFERENCES OldMan/Shaman nodes
# (does not override them) -> their trees stay untouched.
#   Balanced   : ROOT += [ OldMan_RIG03 ]                       (Pack Mule -> Heavy Container rigs)
#   Unbalanced : ROOT += [ OldMan_RIG03, Shaman_PackMule_v1 ]   (+ Shaman Carry Capacity line)
# NOTE: overrides the ROOT -> CONFLICTS with All Weapons Unlockable (also a ROOT override); install one.
set -euo pipefail
export MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*'

REPO="${REPO:-H:/Github Repositories/ScavgirlCarryPerks}"
GAME_PAKS="${GAME_PAKS:-H:/SteamLibrary/steamapps/common/The Forever Winter/Windows/ForeverWinter/Content/Paks}"
AES="0x84B2244BE0AF90C22976D739FA0665569219F4CEA119CEA37C81F2D9ABEE4795"
RETOC="${RETOC:-H:/Github Repositories/AllWeaponsUnlockableFix/tools/retoc/retoc.exe}"
USMAP="${USMAP:-H:/Github Repositories/forever-winter-datamine/datamine/mappings/ForeverWinter-5.4.2.usmap}"
SPDLL="$REPO/tools/skillpatch/bin/Release/net8.0/skillpatch.dll"

ROOT_REL="ForeverWinter/Content/FW/Player/Skills/EarlyAccessTrees/ScavGirl"
ROOT_NAME="SD_Skill_EarlyAccess_ScavGirl_ROOT"
OLDMAN_RIG03="/Game/FW/Player/Skills/ActiveCharacters/OldMan/SkillData/Rigs/SD_Skill_OldMan_RIG03_AllowUse"
SHAMAN_PM1="/Game/FW/Player/Skills/ActiveCharacters/Shaman/SkillData/PackMule/SD_Skill_Shaman_PackMule_v1"
LEG="$REPO/work/root-legacy"
OUT="$REPO/work/root-build"

echo "[1/5] build skillpatch"; dotnet build -c Release -v q --nologo "$REPO/tools/skillpatch/skillpatch.csproj" >/dev/null
echo "[2/5] extract base ScavGirl ROOT"
rm -rf "$LEG"; mkdir -p "$LEG"
"$RETOC" -a "$AES" to-legacy --version UE5_4 -f "$ROOT_NAME" "$GAME_PAKS" "$LEG" >/dev/null 2>&1
SRC="$LEG/$ROOT_REL/$ROOT_NAME.uasset"
echo "[3/5] skillpatch add -> Balanced + Unbalanced ROOT"
rm -rf "$OUT" "$REPO/work/rb-bal" "$REPO/work/rb-unb"
mkdir -p "$REPO/work/rb-bal/$ROOT_REL" "$REPO/work/rb-unb/$ROOT_REL"
dotnet "$SPDLL" add "$SRC" "$USMAP" "$REPO/work/rb-bal/$ROOT_REL/$ROOT_NAME.uasset" \
  "$OLDMAN_RIG03|SD_Skill_OldMan_RIG03_AllowUse"
dotnet "$SPDLL" add "$SRC" "$USMAP" "$REPO/work/rb-unb/$ROOT_REL/$ROOT_NAME.uasset" \
  "$OLDMAN_RIG03|SD_Skill_OldMan_RIG03_AllowUse" \
  "$SHAMAN_PM1|SD_Skill_Shaman_PackMule_v1"
cp "$LEG/scriptobjects.bin" "$REPO/work/rb-bal/"; cp "$LEG/scriptobjects.bin" "$REPO/work/rb-unb/"
echo "[4/5] to-zen -> paks"
mkdir -p "$OUT/ScavgirlCarryPerks-Balanced" "$OUT/ScavgirlCarryPerks-Unbalanced"
"$RETOC" to-zen --version UE5_4 "$REPO/work/rb-bal" "$OUT/ScavgirlCarryPerks-Balanced/ScavGirlCarryPerks_Balanced_P.utoc" >/dev/null 2>&1
"$RETOC" to-zen --version UE5_4 "$REPO/work/rb-unb" "$OUT/ScavgirlCarryPerks-Unbalanced/ScavGirlCarryPerks_Unbalanced_P.utoc" >/dev/null 2>&1
echo "[5/5] verify + inspect"
"$RETOC" verify "$OUT/ScavgirlCarryPerks-Balanced/ScavGirlCarryPerks_Balanced_P.utoc"
"$RETOC" verify "$OUT/ScavgirlCarryPerks-Unbalanced/ScavGirlCarryPerks_Unbalanced_P.utoc"
echo "--- Balanced ROOT ---";   dotnet "$SPDLL" inspect "$REPO/work/rb-bal/$ROOT_REL/$ROOT_NAME.uasset" "$USMAP"
echo "--- Unbalanced ROOT ---"; dotnet "$SPDLL" inspect "$REPO/work/rb-unb/$ROOT_REL/$ROOT_NAME.uasset" "$USMAP"
echo "DONE -> $OUT"
