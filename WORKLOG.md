# ScavGirl Carry Perks — Worklog

## 2026-07-19 — Session 1: design, build & static verification

**Origin.** Spun off from the [All Weapons Unlockable fix](https://github.com/dataterminals/AllWeaponsUnlockableFix).
That mod (#110) accidentally gave ScavGirl carry perks (incl. a **duplicate "Equipment Runner"**
node) by grafting OldMan's whole rig chain onto her tree; the fix removed it to stay weapons-only.
Decision: ship the carry capability back as its own **opt-in** mod, done cleanly. Two variants —
**Balanced** (rigs only) and **Unbalanced** (rigs + Shaman's carry-weight line).

### Design verification (decoded live build 24097213)
Dumped ScavGirl's + OldMan's rig lines, Shaman's PackMule line, and the three roots
(`fwextract dump`, CUE4Parse, usmap `ForeverWinter-5.4.2`). Findings:

- **ScavGirl native rig line:** ROOT → RIG01 *Enhanced* → RIG02 *Enhanced Gunrunner* →
  RIG03 *Equipment Runner* → RIG04 *Equipment Gunrunner* — **RIG04 dead-ends** (no `ChildSkills`).
- **OldMan rig line:** RIG01 *Equipment Runner* → RIG02 *Medium Equipment Gunrunner* →
  RIG03 **Pack Mule** → RIG04 **Heavy Container Gunrunner** (dead-end).
- **The duplicate explained:** OldMan RIG01/RIG02 share the *exact* names **and global tags**
  (`PlayerSkill.Global.Rig.EquipmentRunner.AllowUse` / `…EquipmentRunnerGun.AllowUse`) as ScavGirl's
  own RIG03/RIG04. So grafting OldMan's chain at RIG01 (what #110 did) re-adds nodes she already has.
- **Rig skills use GLOBAL tags** → reusing OldMan's Pack Mule / Heavy Container nodes from ScavGirl's
  tree unlocks the real rigs regardless of the OldMan-namespaced node names.
- **Shaman PackMule v1..v4** = "Carry Capacity", effect `GE_Skill_BagMan_PackMule_v*`
  (`+5% weight & volume` each), a character-agnostic owner buff — chains v1→v2→v3→v4.

**Clean design:** override only `SD_Skill_ScavGirl_RIG04_AllowUse`, giving it a `ChildSkills` array:
- Balanced → `[OldMan_RIG03]` (Pack Mule → Heavy Container).
- Unbalanced → `[OldMan_RIG03, Shaman_PackMule_v1]` (+ Carry Capacity line).

Editing **RIG04 (not the ROOT)** means it's a different package than AWU overrides → they coexist.

### Tooling
Extended `tools/skillpatch` (UAssetAPI 1.1.0, net8) with an **`add`** mode (the counterpart to the
existing remove/`patch` mode built for the AWU fix). `add` synthesises the cross-package import chain
a `ChildSkills` reference needs — a `/Script/CoreUObject.Package` import for the target package plus a
`/Script/FWPlayerSkills.FWSkillDefinition` object import — cloning the class/module names from the
asset's own class import, and inserts the `ChildSkills` array at its schema slot (before `ValueOfXP`).
Added an `imports` dump mode for inspection. Confirmed the synthesised imports are byte-structurally
identical to how the game's own RIG03→RIG04 reference is laid out.

*Gotcha caught in verification:* Git-Bash auto-converted the `/Game/...` argument to
`C:/Program Files/Git/Game/...` (MSYS path translation), corrupting the package-import name on the
first build. Fixed by exporting `MSYS_NO_PATHCONV=1` / `MSYS2_ARG_CONV_EXCL='*'` in the build script.

### Build & verify (no game launch)
`tools/build_variants.sh`: to-legacy extract base RIG04 → `skillpatch add` (Balanced/Unbalanced) →
to-zen → `retoc verify`. Both containers → **verified**.

Decoded the **shipped** paks in full game mounts (0 deserialize failures):
- **Balanced** RIG04 → `ChildSkills = [SD_Skill_OldMan_RIG03_AllowUse]`; override bound (our
  ChildSkills win over base's empty node); Pack Mule → Heavy Container resolve.
- **Unbalanced** RIG04 → `ChildSkills = [SD_Skill_OldMan_RIG03_AllowUse, SD_Skill_Shaman_PackMule_v1]`.
- **Coexistence** (base + Balanced + AWU in one mount): ScavGirl **ROOT = AWU's** version (7 native +
  4 weapon grafts, 0 carry grafts) **and** RIG04 = **ours** simultaneously → they compose.

### Status
- [x] Decode + confirm design (extend native line; no duplicate; global tags; coexists with AWU).
- [x] `skillpatch add` mode.
- [x] Build both variants; `retoc verify`.
- [x] Full-mount decode verify (both variants + AWU coexistence).
- [x] Package `dist/` + readmes + repo docs.
- [ ] **In-game smoke test** (both variants: rigs appear after Equipment Gunrunner; Unbalanced also
      shows the Carry Capacity line; no duplicate Equipment Runner; still coexists with AWU).
- [ ] (optional) Nexus upload — our own mod, so no third-party permission gate.
