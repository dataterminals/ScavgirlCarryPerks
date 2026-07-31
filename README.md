# ScavGirl Carry Perks

A small, standalone mod for *The Forever Winter* that gives **ScavGirl** the big hauler rigs
(**Pack Mule → Heavy Container Gunrunner**) and, optionally, Shaman's **Carry Capacity** weight line —
by grafting them onto her skill-tree **ROOT** as new branches. Built for **24097213 (0.9.3.9.2)**;
**re-verified against build 24479102** (2026-07-31) with no rebuild required.

> **Status:** built and **confirmed in-game** (2026-07-23, live 24097213). **Survives build
> 24479102 unchanged** — all four variants re-checked against the live game: 0 dangling references
> and 0 native skills dropped. Run `bash tools/verify_build.sh` to reproduce. Not yet re-tested
> in-game on 24479102. Four variants ship in
> [`dist/`](dist) — install **exactly one**:
> - **[Balanced](dist/ScavgirlCarryPerks-Balanced)** — Pack Mule + Heavy Container Gunrunner rigs.
> - **[Unbalanced](dist/ScavgirlCarryPerks-Unbalanced)** — the rigs **+** Shaman's Carry Capacity line
>   (+5% weight & volume ×4). "Shaman in a ScavGirl skin."
> - **[Combined-Balanced](dist/ScavgirlCarryPerks-Combined-Balanced)** /
>   **[Combined-Unbalanced](dist/ScavgirlCarryPerks-Combined-Unbalanced)** — the same carry perks
>   **bundled with All Weapons Unlockable's ScavGirl weapon grafts**, for players who run *both* mods.

> ### ⚠ Carry Capacity is broken in the base game — don't overpack
>
> The **rigs work**. The **Carry Capacity** line (Unbalanced variants) is affected by a bug in the
> game itself, **not in this mod** — reproduced with zero mods installed, on BagMan, who has the perk
> natively. The game **drops the effect when you enter a location** (and when you switch characters),
> restoring it only on a full game restart.
>
> **So: do not pack past your base capacity in the hub.** The bonus disappears on load-in and you
> arrive over-encumbered — items you drop in-raid cannot be picked back up. This applies to native
> BagMan and Shaman players too.
>
> The perk's displayed numbers also lie (item weights render inflated, so the fill bar overstates how
> full you are). Details, evidence and testing method: **[`docs/carry-capacity.md`](docs/carry-capacity.md)**.
> A pak cannot fix this; a runtime fix is planned.

## What it does

Grafts carry skills onto ScavGirl's skill-tree **ROOT** (`SD_Skill_EarlyAccess_ScavGirl_ROOT`) as new
branches:

- **Pack Mule Rig → Heavy Container Gunrunner Rig** — reuses OldMan's `RIG03 → RIG04` hauler line.
- **Unbalanced** also adds **Carry Capacity v1 → v4** — Shaman's `PackMule` line
  (`GE_Skill_BagMan_PackMule_v*`): per tier, `+10%` rig weight capacity, `+10%` max weight capacity,
  `+5%` volume capacity. ⚠ Subject to the base-game bug above — see
  [`docs/carry-capacity.md`](docs/carry-capacity.md).

Rig/skill effects are **global** unlock tags (`PlayerSkill.Global.Rig.PackMule.AllowUse`, etc.), so
reusing OldMan's / Shaman's nodes from her tree unlocks the real rigs and grants the real buffs. The
graft only **references** those nodes — it does **not** modify OldMan's or Shaman's own trees, and it
skips OldMan's `RIG01/RIG02`, so there's **no duplicate "Equipment Runner"** node.

## Why a ROOT graft — and the road here

The first design (Session 1) tried to **chain** the rigs onto the *end* of her native rig line by
editing her top rig node `RIG04` ("Equipment Gunrunner Rig"). It passed static verification but
**failed the in-game smoke test** (Session 2): a deep, cross-character graft renders the
directly-referenced node but **not its descendants** — `retoc` repackaging reaches only **one hop**
into borrowed packages. (It also dropped Carry Capacity's first node *underneath* Stamina v5, which is
the "can't find Carry Capacity" / "Stamina covers the Weight skill" the Nexus comments reported.)

An in-game A/B proved a **ROOT-level** graft renders the *full* chains. So the mod now grafts at the
ROOT. Full account in [`WORKLOG.md`](WORKLOG.md) and [`docs/design-notes.md`](docs/design-notes.md).

**Trade-offs** vs the original goal (be aware):
- The carry lines appear as **their own branches**, not chained after her native rig line.
- Pack Mule / Carry Capacity are **root-level** nodes — directly buyable (still cost XP), *not* gated
  behind her native rig progression.
- It **overrides ScavGirl's ROOT**, so it **conflicts with All Weapons Unlockable** (which also edits
  the ROOT). Install one — or use a **Combined** variant, which bundles both.

> A UE4SS-Lua **"deluxe"** variant that restores the *chained-and-gated* layout (by rewriting the live
> skill tree at runtime, sidestepping the one-hop pak limit) is under research — see the WORKLOG.

## Which variant?

| Variant | ScavGirl root gets | Run it… |
|---|---|---|
| **Balanced** | native + Pack Mule → Heavy Container | standalone — **not** alongside AWU |
| **Unbalanced** | + Carry Capacity v1–v4 | standalone — **not** alongside AWU |
| **Combined-Balanced** | native + AWU's 4 weapon grafts + Pack Mule chain | **with** AWU (load *above* it) |
| **Combined-Unbalanced** | + Carry Capacity v1–v4 | **with** AWU (load *above* it) |

Install: drop the pak triple into `…\ForeverWinter\Content\Paks\Mods\` (a signature bypass is required
for any pak mod on this game). The Combined variants must **out-prioritise** AllWeaponsUnlockableFix so
they win the shared ScavGirl-root override; AWU still supplies the other characters + weapon table.

## Layout

| Path | Contents |
|------|----------|
| `dist/` | The four built variants (tracked) — each folder = the pak triple + a `readme.txt`. |
| `tools/build_root.sh` | Build the standalone Balanced/Unbalanced (ROOT graft). |
| `tools/build_combined.sh` | Build the Combined variants (AWU ScavGirl root + carry grafts). |
| `tools/build_diagnostic.sh`, `tools/build_unbfix.sh` | The Session-2 diagnostic A/B builds (kept for the record). |
| `tools/skillpatch/` | UAssetAPI tool: inspect / add / remove `FWSkillDefinition.ChildSkills` entries; `add` synthesises the cross-package import chain. |
| `docs/` | Design + verification notes. |
| `work/` | Decode/staging scratch (gitignored). |
| `WORKLOG.md` | Running log — the full Session-1 → Session-2 account. |

## Building (dev setup)

Needs (all external / gitignored): `retoc` (`retoc.exe`), the game installed, the
`forever-winter-datamine` toolchain (+ `ForeverWinter-5.4.2.usmap`) for decode/verify, and the
.NET 8 SDK (for `skillpatch`). Edit the paths at the top of the build scripts, then run them.

## Credit

Built for *The Forever Winter* (references the game's own skill assets — standard pak modding). The
Combined variants bundle the ScavGirl weapon grafts from **All Weapons Unlockable** (Nexus #110) via
its [fix](https://github.com/dataterminals/AllWeaponsUnlockableFix); any redistribution stays subject
to that mod's original author's permission.
