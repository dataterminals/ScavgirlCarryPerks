# Design & verification — ScavGirl Carry Perks (build 24097213)

## The two rig lines (decoded from the live game)

| Tier | ScavGirl (native) | tag | OldMan | tag |
|---|---|---|---|---|
| RIG01 | Enhanced Rig | `…Rig.Enhanced.AllowUse` | Equipment Runner Rig | `…Rig.EquipmentRunner.AllowUse` |
| RIG02 | Enhanced Gunrunner Rig | `…Rig.EnhancedGun.AllowUse` | Medium Equipment Gunrunner Rig | `…Rig.EquipmentRunnerGun.AllowUse` |
| RIG03 | **Equipment Runner Rig** | `…Rig.EquipmentRunner.AllowUse` | **Pack Mule Rig** | `…Rig.PackMule.AllowUse` |
| RIG04 | **Equipment Gunrunner Rig** *(dead-end)* | `…Rig.EquipmentRunnerGun.AllowUse` | **Heavy Container Gunrunner Rig** *(dead-end)* | `…Rig.PackMuleGun.AllowUse` |

Each node's `SkillEffects` is a global `GE_Skill_Global_RIG_*_AllowUse` and its `SkillTag` is a
global `PlayerSkill.Global.Rig.*` tag. All tags are **global**, so the character namespace in a
node's *name* is cosmetic — a node bought from any tree grants the same global rig unlock.

## Why the old mod duplicated "Equipment Runner"

`SD_Skill_OldMan_RIG01_AllowUse` is literally named **"Equipment Runner Rig"** with tag
`PlayerSkill.Global.Rig.EquipmentRunner.AllowUse` — identical to ScavGirl's native **RIG03**. OldMan
RIG02 likewise mirrors ScavGirl RIG04's tag. All Weapons Unlockable grafted OldMan's chain at
**RIG01**, so ScavGirl received a second Equipment Runner / Gunrunner before reaching Pack Mule —
the duplicate a tester reported.

## The clean graft

Skip OldMan RIG01/RIG02. Give ScavGirl's dead-end **RIG04** a `ChildSkills` pointing at
**OldMan RIG03 (Pack Mule)**, which already chains to **OldMan RIG04 (Heavy Container)**:

```
… → Equipment Gunrunner (ScavGirl RIG04)
        → Pack Mule (OldMan RIG03) → Heavy Container Gunrunner (OldMan RIG04)   [Balanced]
        → Carry Capacity v1 → v2 → v3 → v4 (Shaman PackMule line)               [Unbalanced adds this]
```

- **Balanced**: `ChildSkills = [OldMan_RIG03]`
- **Unbalanced**: `ChildSkills = [OldMan_RIG03, Shaman_PackMule_v1]`
  (Shaman's "Carry Capacity" line: `GE_Skill_BagMan_PackMule_v*`, +5% weight & volume per tier.)

Overriding **RIG04** (not the skill-tree ROOT) is what lets this coexist with All Weapons Unlockable,
which overrides the ROOT — different packages, no collision.

## How `ChildSkills` cross-package references are laid out

A reference to skill *X* in package *P* needs two synthesised imports (mirrors the game's own
RIG03→RIG04 reference exactly):

```
Package import:  /Script/CoreUObject.Package            outer=<null>   obj = P (the /Game/... path)
Object  import:  /Script/FWPlayerSkills.FWSkillDefinition outer=<pkg>  obj = X (the skill name)
```

`tools/skillpatch add` builds these — reusing the `FWSkillDefinition` class name and the
`/Script/FWPlayerSkills` module name from the target asset's own class import — then appends an
`ObjectProperty` (value = the object import) to `ChildSkills`, creating the array at its schema slot
(before `ValueOfXP`) if the node had none.

## Verification (no game launch)

- `retoc verify` on both containers → **verified**.
- Decoded the **shipped** paks in full game mounts (`fwextract`, 0 deserialize failures):
  - Balanced RIG04 → `ChildSkills = [SD_Skill_OldMan_RIG03_AllowUse]` (override won over base's
    empty node; Pack Mule → Heavy Container resolve).
  - Unbalanced RIG04 → `ChildSkills = [SD_Skill_OldMan_RIG03_AllowUse, SD_Skill_Shaman_PackMule_v1]`.
  - **Coexistence** (base + Balanced + All Weapons Unlockable in one mount): ScavGirl ROOT = AWU's
    version (7 native + 4 weapon grafts, **0** carry grafts) while RIG04 = ours → they compose.

## Caveats

- Static verification ≠ in-game proof. Needs a smoke test: both variants show the new rigs after
  "Equipment Gunrunner Rig"; Unbalanced also shows the Carry Capacity line; no duplicate node.
- The XP costs are the rigs' native values (Pack Mule 14000, Heavy Container 22500), gated after
  ScavGirl's full native rig line.
- A patch that reworks ScavGirl's / OldMan's / Shaman's skill lines warrants a rebuild
  (`tools/build_variants.sh`).
