# ScavGirl Carry Perks

A small, standalone mod for *The Forever Winter* that gives **ScavGirl** the big hauler rigs
(and, optionally, Shaman's carry-weight line) by cleanly **extending her own rig skill line** —
targeting the current game build.

> **Status:** built & statically verified against build **24097213 (0.9.3.9.2)**. Two variants
> shipped in [`dist/`](dist). Pending an in-game smoke test.
> Ships two files (install exactly one):
> - **[Balanced](dist/ScavgirlCarryPerks-Balanced)** — Pack Mule + Heavy Container Gunrunner rigs.
> - **[Unbalanced](dist/ScavgirlCarryPerks-Unbalanced)** — the rigs **+** Shaman's "Carry Capacity"
>   weight/volume line ("Shaman in a ScavGirl skin").

## What it does

ScavGirl's native rig skill line ends at **Equipment Gunrunner Rig** (`RIG04`, a dead-end node).
This mod points that node at **OldMan's Pack Mule Rig** (`RIG03`), which already chains to his
**Heavy Container Gunrunner Rig** (`RIG04`):

```
ScavGirl:  Enhanced -> Enhanced Gunrunner -> Equipment Runner -> Equipment Gunrunner  (vanilla dead-end)
                                                                        └─▶ Pack Mule -> Heavy Container   ← added
Unbalanced also adds:                                                    └─▶ Carry Capacity v1..v4         ← added
```

Rig skills grant **global** unlock tags (`PlayerSkill.Global.Rig.PackMule.AllowUse`, etc.), so
reusing OldMan's nodes from ScavGirl's tree unlocks the real rigs. The "Carry Capacity" nodes are
Shaman's `PackMule` line (`+5% weight & volume` each), a plain owner stat buff.

## Why it exists (and why it's built this way)

The community mod **All Weapons Unlockable** (Nexus #110) *accidentally* gave ScavGirl carry perks
by grafting OldMan's **entire** `RIG01→04` chain onto her skill-tree root — and OldMan's RIG01/RIG02
are named *"Equipment Runner"* / *"…Gunrunner"* with the **same global tags** as ScavGirl's own
RIG03/RIG04, so she got a **duplicate "Equipment Runner"** node. The
[fix for #110](https://github.com/dataterminals/AllWeaponsUnlockableFix) **removed** that accident
to keep that mod weapons-only.

This mod puts the carry capability back **on purpose, done right**: skip OldMan's duplicate RIG01/02
and hook only **Pack Mule (RIG03) → Heavy Container (RIG04)** onto the end of ScavGirl's native line.
No duplicate node, single clean progression.

Because it edits **`SD_Skill_ScavGirl_RIG04_AllowUse`** (one node) rather than the skill-tree **ROOT**,
it also **coexists with All Weapons Unlockable** — different packages, no conflict (verified).

## Layout

| Path | Contents |
|------|----------|
| `dist/` | The two built variants (tracked). Each folder = the pak triple + a `readme.txt`. |
| `tools/skillpatch/` | UAssetAPI tool: inspect / add / remove entries in an `FWSkillDefinition.ChildSkills` array. The `add` mode synthesises the cross-package import chain. |
| `tools/build_variants.sh` | Reproducible build (extract → skillpatch add → cook → verify). |
| `docs/` | Design + verification notes. |
| `work/` | Decode/staging scratch + JSON dumps (gitignored). |
| `WORKLOG.md` | Running log. |

## Building (dev setup)

Needs (all external / gitignored): `retoc` (`retoc.exe`), the game installed, the
`forever-winter-datamine` toolchain (+ `ForeverWinter-5.4.2.usmap`) for decode/verify, and the
.NET 8 SDK (for `skillpatch`). Edit the paths at the top of `tools/build_variants.sh`, then run it.

## Credit

Built for *The Forever Winter* (references the game's own skill assets — standard pak modding).
The idea surfaced while fixing **All Weapons Unlockable** (#110); this is an independent, deliberate
implementation, not a copy of that mod.
