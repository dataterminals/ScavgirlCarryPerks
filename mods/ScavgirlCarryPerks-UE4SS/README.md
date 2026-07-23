# ScavGirl Carry Perks — UE4SS "deluxe" (runtime, chained + gated)

The runtime counterpart to the pak variants. Instead of grafting carry skills onto ScavGirl's
**ROOT** as separate branches (what the pak does, because a pak can only reach one hop into borrowed
nodes), this UE4SS Lua mod edits the **live** skill tree at runtime: it force-loads OldMan's Pack
Mule chain (and, in deluxe, Shaman's Carry Capacity line) with `LoadAsset` so the whole chain is
memory-resident, then appends it to the live `SD_Skill_ScavGirl_RIG04_AllowUse.ChildSkills`.

Result — the layout the pak **can't** give you:
- Pack Mule → Heavy Container (→ Carry Capacity v1–v4) hang off the **end of her native rig line**.
- Each is **gated** behind its parent (Pack Mule behind Equipment Gunrunner Rig, etc.).

## Balanced vs deluxe

One flag at the top of `Scripts/main.lua`:
- `INCLUDE_SHAMAN = false` → rigs only (Balanced).
- `INCLUDE_SHAMAN = true` → rigs + Carry Capacity v1–v4 (deluxe / Unbalanced).

## Requirements & install

- **RE-UE4SS `v3.0.1-894-g2172883`** (the TFW-compatible pin — see
  [tfworkbench-compat-research](https://github.com/dataterminals/tfworkbench-compat-research)).
  Plain v3.0.1 does not load on TFW's UE 5.4.2 build.
- Launch through MO2 with RE-UE4SS active (Root Builder enabled). Deploy the mod folder to
  `…\Binaries\Win64\ue4ss\Mods\ScavgirlCarryPerks\` (or add `ScavgirlCarryPerks : 1` to
  `ue4ss\Mods\mods.txt`). The MO2 staging mirror is `Root\Windows\ForeverWinter\Binaries\Win64\ue4ss\Mods\ScavgirlCarryPerks\`.
- **Do NOT run alongside a ScavGirlCarryPerks pak variant** — both edit RIG04's children; you'd get a
  duplicate Pack Mule. This is an *alternative* to the paks, not an add-on.

## How it works (and why runtime)

A pak override of RIG04 renders only the directly-referenced node (Pack Mule) but not its descendants
— `retoc` doesn't re-expand ScavGirl's cooked dependency bundle, so the borrowed chain is never made
resident. `LoadAsset` at runtime makes every node resident, so the game's **native** `ChildSkills`
tree-walker (in `WBP_SkillPanel::InitialiseSkills`) renders the full chain. The graft runs on
`PlayerController:ClientRestart` (deferred, on the game thread), is idempotent (skips nodes already
present), and touches no save data (skill definitions are static assets; unlocks are stored as the
global tags the base game already defines).

> **Status:** prototype pending in-game validation. Open risks (all high-confidence per the design
> plan in [`docs/ue4ss-plan.md`](../../docs/ue4ss-plan.md)): the `children[n+1] = obj` TArray grow on
> the pinned build, and full-chain render/gating once resident.
