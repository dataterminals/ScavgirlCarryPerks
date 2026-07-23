# UE4SS "deluxe" variant — design plan (chained + gated carry graft)

The pak variants graft at the ROOT (separate root-level branches) because a pak can only reach **one
hop** into borrowed nodes. The UE4SS variant does what the pak can't: chain the carry line onto the
**end of ScavGirl's native rig line**, gated, by editing the live tree at runtime. Implemented in
[`mods/ScavgirlCarryPerks-UE4SS/Scripts/main.lua`](../mods/ScavgirlCarryPerks-UE4SS/Scripts/main.lua).

## Why the pak failed and runtime fixes it

The native skill-tree walker reads `RIG04.ChildSkills`, gets Pack Mule, but Pack Mule's own
`ChildSkills` → Heavy Container was never made **memory-resident** by ScavGirl's hand-edited package
(`retoc` repackages one asset without re-expanding the ROOT's cooked dependency bundle). So the pak
rendered one hop. `LoadAsset` at runtime force-loads every node, so the whole chain is resident and
the native walker renders it in full.

## Runtime model (decoded, build 24097213)

- The rig/character tree is native `FWSkillDefinition` (`/Script/FWPlayerSkills`), rendered by
  `WBP_SkillPanel` (`/Game/FW/UI/MainMenu/UMG/SkillTree/`); tree build entry = `Construct →
  InitialiseSkills`. Nodes are `WBP_Skill_Button` (one skill each, no child recursion).
- The string `"ChildSkills"` appears in **no** Blueprint bytecode while `FWSkillDefinition` /
  `FWPlayerSkillsComponent` are referenced throughout → **the `ChildSkills` BFS/tier-walk is native
  C++**; Blueprints just call native getters and display the returned objects. No X/Y coordinate
  fields (layout is graph-depth). This is why editing the live `ChildSkills` graph renders + gates.
- Do NOT confuse with the Bagman `/Game/SkillTreeSystem/` DataTable tree (`DT_SkillTreeSystem`,
  `ChildSkillID`/`SkillTier`) — that's the consumables/prestige tree, irrelevant here.

## The mechanism (mirrors FWStealth)

- **Hook:** `RegisterHook("/Script/Engine.PlayerController:ClientRestart", …)` — native, reliably
  hookable, fires on spawn/level load. Do the work in `ExecuteWithDelay(1000, …) → ExecuteInGameThread`
  (assets load lazily; UObject mutation must be on the game thread). Also once at load.
  - *Why not hook `InitialiseSkills`:* it's a Blueprint UFunction → UE4SS fires the callback **after**
    the body, so the graft would only show on the 2nd open. Applying early on `ClientRestart` (before
    the panel is ever opened) sidesteps that.
- **Force-load** RIG04 + Pack Mule + Heavy Container (+ Shaman v1–v4 for deluxe) via `LoadAsset`.
- **Append** to the live array: `children[children:GetArrayNum()+1] = obj`. Indexed assignment past
  the end grows a UE4SS `TArray` (issue #435 / PR #436, merged 2024-04 — present on the pin). RIG04's
  `ChildSkills` is empty (bare leaf) so it grows from 0. Object-pointer into an `ObjectProperty` slot
  is the supported path (not the broken struct-userdata case of #378).
- **Idempotent:** skip if the child (by short FName) is already present — `ClientRestart` re-fires.
- **Gating** is intrinsic to the parent→child edge (`CanUnlockSkillForPlayer`); only one cross-tree
  edge is added (RIG04→PackMule, +RIG04→ShamanV1 for deluxe), the intra-OldMan/Shaman edges already exist.

## Requirements

- **RE-UE4SS `v3.0.1-894-g2172883`** (the TFW pin; plain v3.0.1 fails the FText AOB scan on UE 5.4.2;
  `-894` is the last-good before the `-929` `FUObjectArray` change, and postdates PR #436). Pure Lua,
  so not subject to TFWWorkbench's C++ ABI break.
- Launch via MO2 with RE-UE4SS + Root Builder. **Not** to be run alongside a pak variant (both edit
  RIG04 → duplicate Pack Mule).
- No save-corruption risk: skill defs are static assets; unlocks store the base game's global tags.

## Open risks to validate in-game (all high-confidence)

1. `children[n+1] = obj` grows the array to `n+1` on `-894` and reads back the right node.
2. Grafted nodes are purchasable, grant the rig/buff, and gate behind Equipment Gunrunner Rig.
3. Full chain renders (Pack Mule → Heavy Container → Carry Capacity v1–v4) — i.e. `LoadAsset` truly
   makes descendants resident.
4. `LoadAsset` / `StaticFindObject` path resolution (fallback: `FindObject("FWSkillDefinition", short)`).
5. Borrowed nodes not GC'd across level transitions (the `ChildSkills` hard-ref + re-graft cover this).

*(Full research record — including the FWStealth idiom extraction and decoded UI blueprint paths —
was produced 2026-07-23; key source files listed in [`WORKLOG.md`](../WORKLOG.md).)*
