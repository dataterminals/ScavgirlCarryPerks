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

Shaman's `PackMule v1..v4` = "Carry Capacity", chaining v1→v2→v3→v4. Corrected 2026-07-25 — the
original note here called it "a character-agnostic owner buff (+5% weight & volume each)", which was
wrong twice over:

- Its `SkillTag` is **`PlayerSkill.BagMan.PackMule.v*`** — another character's namespace, not global.
  Shaman's nodes are duplicates of BagMan's, carrying BagMan's tags and pointing at BagMan's GEs.
  (Base-game precedent: Shaman's `SprintingExpert` likewise carries *ScavGirl's* tags. Of 143 skill
  nodes, only these 8 borrow another character's namespace, and all 8 are in Shaman's tree.)
- The effect is **not** +5% across the board. `GE_Skill_BagMan_PackMule_v*` is Infinite duration, no
  tag requirements, and applies three additive modifiers on `FWPlayerAttributeSet_SkillTree`:
  `RigVolumeCapacityModifier +0.05`, `RigWeightCapacityModifier +0.10`,
  `RigMaxWeightCapacityModifier +0.10`. All four tiers are identical. All three are capacity-side —
  confirmed against the attribute set's names in the shipping exe; nothing in that set multiplies
  item weight.

**The perk is broken in the base game — see [`carry-capacity.md`](carry-capacity.md).** It works, but
the game drops it on character switch and on raid entry. Not our bug, and not fixable from a pak.

## How the skill tree lays out (the decisive fact)

`FWSkillDefinition` nodes carry **no coordinate fields** (`SkillName`, `SkillDescription`,
`SkillTexture`, `ChildSkills`, `ValueOfXP`, `SkillEffects`, `SkillTag` — that's all). The tree UI
**auto-lays-out by walking `ChildSkills` from the ROOT**: column = depth from ROOT, row = branch.

## Two grafts were tried. Only the ROOT graft works in-game.

### ✗ Deep graft (RIG04) — Session 1, FAILED the in-game test
Give ScavGirl's dead-end `RIG04` a `ChildSkills` pointing at OldMan's Pack Mule. Intent: chain the
hauler rigs onto the *end* of her native line, gated behind it, and coexist with All Weapons
Unlockable (which overrides the ROOT, a different package). It passed `retoc verify` and full-mount
decode — but **in-game it renders only one hop**: Pack Mule appears (column 5) but its child Heavy
Container does **not**, and further grafts onto Pack Mule/Heavy Container render nothing. `retoc`
repackages a single overridden asset without re-expanding the ROOT's cooked dependency bundle, so a
borrowed chain is pulled in only as far as it is *directly* referenced from ScavGirl's tree — one hop.
Worse, `RIG04`'s 2nd child (Carry Capacity v1) overflowed onto **Stamina v5**'s cell and rendered
*under* it — the "can't find Carry Capacity" the Nexus comments reported.

### ✓ ROOT graft — Session 2, CONFIRMED in-game
Append the carry chain heads directly to `SD_Skill_EarlyAccess_ScavGirl_ROOT`:

```
ROOT ├─ …native branches…
     ├─ Pack Mule Rig (OldMan_RIG03) → Heavy Container Gunrunner (OldMan_RIG04)        [Balanced]
     └─ Carry Capacity v1 → v2 → v3 → v4 (Shaman PackMule line)                        [Unbalanced adds this]
```

- **Balanced**: `ROOT.ChildSkills += [OldMan_RIG03]`
- **Unbalanced**: `ROOT.ChildSkills += [OldMan_RIG03, Shaman_PackMule_v1]`
- **Combined** (for AWU users): the same appended onto AllWeaponsUnlockableFix's **clean 11-child**
  ScavGirl root (native + 4 weapon grafts) → 12 / 13 children.

From the ROOT the walker renders each head **and its full native chain** (Pack Mule→Heavy Container;
Carry Capacity v1→v4). The graft only *references* OldMan/Shaman nodes — it does not override them, so
their trees are untouched — and it skips OldMan RIG01/RIG02, so there is **no duplicate Equipment
Runner**.

**Trade-offs** (inherent to grafting at the ROOT with a pak): the carry lines are their own branches,
not chained after her native rigs; they are root-level (directly buyable, XP-cost only, ungated); and
a ROOT override **conflicts** with All Weapons Unlockable — hence the Combined variant. A UE4SS-Lua
runtime variant could restore chained-and-gated placement by editing the live tree (bypassing the
one-hop pak limit); under research.

## How `ChildSkills` cross-package references are laid out

A reference to skill *X* in package *P* needs two synthesised imports (mirrors the game's own
RIG03→RIG04 reference exactly):

```
Package import:  /Script/CoreUObject.Package             outer=<null>   obj = P (the /Game/... path)
Object  import:  /Script/FWPlayerSkills.FWSkillDefinition outer=<pkg>   obj = X (the skill name)
```

`tools/skillpatch add` builds these — reusing the `FWSkillDefinition` class name and the
`/Script/FWPlayerSkills` module name from the target asset's own class import — then appends an
`ObjectProperty` to `ChildSkills`.

## Verification

- `retoc verify` on all four containers → **verified**.
- Full-mount decode-assert of each shipped pak (`retoc to-legacy`, 0 fails, 0 `UnknownPackage`):
  Balanced ROOT = 8 children, Unbalanced = 9, Combined-Balanced = 12, Combined-Unbalanced = 13.
- **In-game (2026-07-23, MO2, live 24097213):** Unbalanced renders Pack Mule→Heavy Container **and**
  Carry Capacity v1→v4 as their own rows, no collision, no duplicate. Combined-Unbalanced renders the
  weapon trainings **plus** both carry lines on one tree while winning the ScavGirl-root conflict.

## Caveats

- `retoc verify` passing is **not** in-game proof — Session 1's deep graft verified clean yet didn't
  work. Always smoke-test skill-tree changes in-game.
- A game patch reworking ScavGirl's / OldMan's / Shaman's lines warrants a rebuild.
