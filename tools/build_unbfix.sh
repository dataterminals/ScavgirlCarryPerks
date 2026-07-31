#!/usr/bin/env bash
# UNBALANCED collision-fix candidates. The deep graft RENDERS; the only bug is that
# Carry Capacity v1 (RIG04's 2nd child) overflows onto Stamina v5 (col5) and hides under it.
# Fix: keep RIG04 -> Pack Mule (single child, clean rig chain), and hang the Carry Capacity
# line further right (col6+) where the grid is empty. Two shapes to A/B in-game:
#
#   FIX-A (branch off Pack Mule):   RIG04->PackMule->[HeavyContainer, CarryCapacity v1..v4]
#                                   Carry Capacity reachable after Pack Mule; predicted col6 row5.
#   FIX-B (chain off HeavyContainer): RIG04->PackMule->HeavyContainer->CarryCapacity v1..v4
#                                   Pure linear, ZERO overflow rows -> zero collision risk; gated behind Heavy Container.
#
# Both lightly touch an OldMan rig node (so OldMan's own tree also gains the carry line) — a
# scope note to resolve for the final ship, irrelevant to this layout test.
set -euo pipefail
export MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*'

REPO="${REPO:-H:/Github Repositories/ScavgirlCarryPerks}"
GAME_PAKS="${GAME_PAKS:-H:/SteamLibrary/steamapps/common/The Forever Winter/Windows/ForeverWinter/Content/Paks}"
AES="0x84B2244BE0AF90C22976D739FA0665569219F4CEA119CEA37C81F2D9ABEE4795"
RETOC="${RETOC:-H:/Github Repositories/AllWeaponsUnlockableFix/tools/retoc/retoc.exe}"
USMAP="${USMAP:-H:/Github Repositories/forever-winter-datamine/datamine/mappings/ForeverWinter-5.4.2.usmap}"
SPDLL="$REPO/tools/skillpatch/bin/Release/net8.0/skillpatch.dll"

SCAV_REL="ForeverWinter/Content/FW/Player/Skills/ActiveCharacters/ScavGirl/SkillData/Rigs"
OLD_REL="ForeverWinter/Content/FW/Player/Skills/ActiveCharacters/OldMan/SkillData/Rigs"
OLDMAN_RIG03="/Game/FW/Player/Skills/ActiveCharacters/OldMan/SkillData/Rigs/SD_Skill_OldMan_RIG03_AllowUse"
SHAMAN_PM1="/Game/FW/Player/Skills/ActiveCharacters/Shaman/SkillData/PackMule/SD_Skill_Shaman_PackMule_v1"
LEG="$REPO/work/unbfix-legacy"
OUT="$REPO/work/unbfix"

echo "[1/5] build skillpatch"
dotnet build -c Release -v q --nologo "$REPO/tools/skillpatch/skillpatch.csproj" >/dev/null

echo "[2/5] to-legacy extract base ScavGirl RIG04, OldMan RIG03, OldMan RIG04"
rm -rf "$LEG"; mkdir -p "$LEG"
for A in SD_Skill_ScavGirl_RIG04_AllowUse SD_Skill_OldMan_RIG03_AllowUse SD_Skill_OldMan_RIG04_AllowUse; do
  "$RETOC" -a "$AES" to-legacy --version UE5_4 -f "$A" "$GAME_PAKS" "$LEG" >/dev/null 2>&1
done
SCAV_RIG04="$LEG/$SCAV_REL/SD_Skill_ScavGirl_RIG04_AllowUse.uasset"
OLD_RIG03="$LEG/$OLD_REL/SD_Skill_OldMan_RIG03_AllowUse.uasset"
OLD_RIG04="$LEG/$OLD_REL/SD_Skill_OldMan_RIG04_AllowUse.uasset"
ls "$SCAV_RIG04" "$OLD_RIG03" "$OLD_RIG04" >/dev/null

echo "[3/5] assemble FIX-A and FIX-B"
rm -rf "$OUT" "$REPO/work/build-fixA" "$REPO/work/build-fixB"
mkdir -p "$REPO/work/build-fixA/$SCAV_REL" "$REPO/work/build-fixA/$OLD_REL"
mkdir -p "$REPO/work/build-fixB/$SCAV_REL" "$REPO/work/build-fixB/$OLD_REL"

# ScavGirl RIG04 -> [Pack Mule] only  (identical for both fixes = clean rig chain)
for V in A B; do
  dotnet "$SPDLL" add "$SCAV_RIG04" "$USMAP" "$REPO/work/build-fix$V/$SCAV_REL/SD_Skill_ScavGirl_RIG04_AllowUse.uasset" \
    "$OLDMAN_RIG03|SD_Skill_OldMan_RIG03_AllowUse" >/dev/null
done
# FIX-A: OldMan RIG03 (Pack Mule) += Carry Capacity v1  -> [HeavyContainer, CarryCap]
dotnet "$SPDLL" add "$OLD_RIG03" "$USMAP" "$REPO/work/build-fixA/$OLD_REL/SD_Skill_OldMan_RIG03_AllowUse.uasset" \
  "$SHAMAN_PM1|SD_Skill_Shaman_PackMule_v1"
# FIX-B: OldMan RIG04 (Heavy Container) += Carry Capacity v1  -> [CarryCap]
dotnet "$SPDLL" add "$OLD_RIG04" "$USMAP" "$REPO/work/build-fixB/$OLD_REL/SD_Skill_OldMan_RIG04_AllowUse.uasset" \
  "$SHAMAN_PM1|SD_Skill_Shaman_PackMule_v1"

cp "$LEG/scriptobjects.bin" "$REPO/work/build-fixA/"
cp "$LEG/scriptobjects.bin" "$REPO/work/build-fixB/"

echo "[4/5] to-zen -> paks"
mkdir -p "$OUT/ScavGirlCarry_UNBFIXA" "$OUT/ScavGirlCarry_UNBFIXB"
"$RETOC" to-zen --version UE5_4 "$REPO/work/build-fixA" "$OUT/ScavGirlCarry_UNBFIXA/ScavGirlCarry_UNBFIXA_P.utoc" >/dev/null 2>&1
"$RETOC" to-zen --version UE5_4 "$REPO/work/build-fixB" "$OUT/ScavGirlCarry_UNBFIXB/ScavGirlCarry_UNBFIXB_P.utoc" >/dev/null 2>&1

echo "[5/5] verify + inspect"
"$RETOC" verify "$OUT/ScavGirlCarry_UNBFIXA/ScavGirlCarry_UNBFIXA_P.utoc"
"$RETOC" verify "$OUT/ScavGirlCarry_UNBFIXB/ScavGirlCarry_UNBFIXB_P.utoc"
echo "--- FIX-A ScavGirl RIG04 ---"; dotnet "$SPDLL" inspect "$REPO/work/build-fixA/$SCAV_REL/SD_Skill_ScavGirl_RIG04_AllowUse.uasset" "$USMAP"
echo "--- FIX-A OldMan RIG03 ---";   dotnet "$SPDLL" inspect "$REPO/work/build-fixA/$OLD_REL/SD_Skill_OldMan_RIG03_AllowUse.uasset" "$USMAP"
echo "--- FIX-B OldMan RIG04 ---";   dotnet "$SPDLL" inspect "$REPO/work/build-fixB/$OLD_REL/SD_Skill_OldMan_RIG04_AllowUse.uasset" "$USMAP"
echo "DONE -> $OUT"; find "$OUT" -type f