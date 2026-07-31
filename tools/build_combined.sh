#!/usr/bin/env bash
# COMBINED companion — ScavGirl root carrying AllWeaponsUnlockableFix's 4 weapon grafts PLUS our
# carry grafts, for users who run BOTH mods. Ships ONLY ScavGirl's root; load it at HIGHER priority
# than AllWeaponsUnlockableFix so it supersedes AWU's ScavGirl root (AWU still provides the other 6
# character roots + weapon table). Based on the CLEAN 11-child AWU dist root (no OldMan_RIG01 duplicate).
#   Combined-Balanced   : AWU root(11) + [OldMan_RIG03]                     -> 12 (native+weapons+PackMule)
#   Combined-Unbalanced : AWU root(11) + [OldMan_RIG03, Shaman_PackMule_v1] -> 13 (+ Carry Capacity)
set -euo pipefail
export MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL='*'

REPO="${REPO:-H:/Github Repositories/ScavgirlCarryPerks}"
GAME_PAKS="${GAME_PAKS:-H:/SteamLibrary/steamapps/common/The Forever Winter/Windows/ForeverWinter/Content/Paks}"
AES="0x84B2244BE0AF90C22976D739FA0665569219F4CEA119CEA37C81F2D9ABEE4795"
RETOC="${RETOC:-H:/Github Repositories/AllWeaponsUnlockableFix/tools/retoc/retoc.exe}"
USMAP="${USMAP:-H:/Github Repositories/forever-winter-datamine/datamine/mappings/ForeverWinter-5.4.2.usmap}"
SPDLL="$REPO/tools/skillpatch/bin/Release/net8.0/skillpatch.dll"
AWU_PAK="${AWU_PAK:-H:/Github Repositories/AllWeaponsUnlockableFix/dist/AllWeaponsUnlockableFix}"

ROOT_REL="ForeverWinter/Content/FW/Player/Skills/EarlyAccessTrees/ScavGirl"
ROOT_NAME="SD_Skill_EarlyAccess_ScavGirl_ROOT"
OLDMAN_RIG03="/Game/FW/Player/Skills/ActiveCharacters/OldMan/SkillData/Rigs/SD_Skill_OldMan_RIG03_AllowUse"
SHAMAN_PM1="/Game/FW/Player/Skills/ActiveCharacters/Shaman/SkillData/PackMule/SD_Skill_Shaman_PackMule_v1"
MNT="$REPO/work/comb-mnt"; LEG="$REPO/work/comb-legacy"; OUT="$REPO/work/combined"

echo "[1/5] build skillpatch"; dotnet build -c Release -v q --nologo "$REPO/tools/skillpatch/skillpatch.csproj" >/dev/null
echo "[2/5] full mount (base + AWU dist) -> extract AWU's clean ScavGirl root"
rm -rf "$MNT" "$LEG"; mkdir -p "$MNT" "$LEG"; cp -l "$GAME_PAKS"/* "$MNT"/ 2>/dev/null
for ext in pak ucas utoc; do cp "$AWU_PAK/AllWeaponsUnlockable_P.$ext" "$MNT/zzz_awu_P.$ext"; done
"$RETOC" -a "$AES" to-legacy --version UE5_4 -f "$ROOT_NAME" "$MNT" "$LEG" >/dev/null 2>&1
rm -rf "$MNT"
SRC="$LEG/$ROOT_REL/$ROOT_NAME.uasset"
[ -f "$LEG/scriptobjects.bin" ] || { echo "ERROR: no scriptobjects.bin from extract"; exit 1; }
echo "  base children:"; dotnet "$SPDLL" inspect "$SRC" "$USMAP" | grep -c "SD_Skill\|SD_Prestige" | sed 's/^/    /'
echo "[3/5] skillpatch add carry -> Combined Balanced + Unbalanced"
rm -rf "$OUT" "$REPO/work/cb-bal" "$REPO/work/cb-unb"
mkdir -p "$REPO/work/cb-bal/$ROOT_REL" "$REPO/work/cb-unb/$ROOT_REL"
dotnet "$SPDLL" add "$SRC" "$USMAP" "$REPO/work/cb-bal/$ROOT_REL/$ROOT_NAME.uasset" \
  "$OLDMAN_RIG03|SD_Skill_OldMan_RIG03_AllowUse"
dotnet "$SPDLL" add "$SRC" "$USMAP" "$REPO/work/cb-unb/$ROOT_REL/$ROOT_NAME.uasset" \
  "$OLDMAN_RIG03|SD_Skill_OldMan_RIG03_AllowUse" \
  "$SHAMAN_PM1|SD_Skill_Shaman_PackMule_v1"
cp "$LEG/scriptobjects.bin" "$REPO/work/cb-bal/"; cp "$LEG/scriptobjects.bin" "$REPO/work/cb-unb/"
echo "[4/5] to-zen -> paks"
mkdir -p "$OUT/Combined-Balanced" "$OUT/Combined-Unbalanced"
"$RETOC" to-zen --version UE5_4 "$REPO/work/cb-bal" "$OUT/Combined-Balanced/ScavGirlCarry_AWU_Balanced_P.utoc" >/dev/null 2>&1
"$RETOC" to-zen --version UE5_4 "$REPO/work/cb-unb" "$OUT/Combined-Unbalanced/ScavGirlCarry_AWU_Unbalanced_P.utoc" >/dev/null 2>&1
echo "[5/5] verify + inspect"
"$RETOC" verify "$OUT/Combined-Balanced/ScavGirlCarry_AWU_Balanced_P.utoc"
"$RETOC" verify "$OUT/Combined-Unbalanced/ScavGirlCarry_AWU_Unbalanced_P.utoc"
echo "--- Combined-Unbalanced ROOT ---"; dotnet "$SPDLL" inspect "$REPO/work/cb-unb/$ROOT_REL/$ROOT_NAME.uasset" "$USMAP"
echo "DONE -> $OUT"
