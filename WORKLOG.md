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

## 2026-07-23 — Session 2: in-game smoke test → deep graft fails → pivot to ROOT graft

**The smoke test came back (in-game, live 24097213, via MO2) and it overturned the Session-1 design.**
Field reports (Nexus comments) said the shipped mod's carry perks didn't appear. Ran a controlled
A/B in MO2 to find out why.

### Finding 1 — the deep RIG04 graft renders only ONE hop
Built two diagnostic paks, identical carry content (Pack Mule + Carry Capacity), differing only in
attach point: **DEEP** (on ScavGirl `RIG04`, the shipped approach) vs **ROOT** (on
`SD_Skill_EarlyAccess_ScavGirl_ROOT`).
- **DEEP**: Pack Mule *does* render at column 5, chained after Equipment Gunrunner — so the Session-1
  claim wasn't "nothing renders." BUT its descendants do **not**: grafting further children onto
  Pack Mule / Heavy Container (UNBFIX-A/B) rendered nothing new. A cross-character graft reached via
  a deep override pulls in only the directly-referenced node — the cooked dependency bundle (retoc
  repackages, it doesn't re-expand bundles) reaches **one hop**, no further.
- Worse, **Carry Capacity v1** (RIG04's 2nd child) overflowed onto **Stamina v5**'s grid cell and
  rendered *underneath* it — hover only picked up Stamina v5. That is exactly the "can't find Carry
  Capacity" / "Stamina Lv5 covers the Weight skill" field reports. Not a
  non-render — an **occluded** render.

### Finding 2 — a ROOT graft renders the FULL chains (the fix)
**ROOT** graft → confirmed in-game: `Pack Mule → Heavy Container Gunrunner` **and** `Carry Capacity
v1 → v2 → v3 → v4` render in full as their own rows, no collision, **no duplicate Equipment Runner**.
Matches the AWU Session-2 tester's observation that root grafts render whole chains. So: **graft at
the ROOT, not deep.** The graft only *references* OldMan/Shaman nodes (doesn't override them) → their
trees stay untouched.

Trade-offs accepted vs the original goal: carry lines are their **own branches** (not chained after
her native rigs) and become **root-level** (directly buyable, still XP-cost, not gated behind the
native rig line). And a ROOT override **conflicts** with All Weapons Unlockable (also a ROOT
override) — so the Session-1 "coexists with AWU" claim is **retracted**.

### Built & confirmed (in-game) — 4 variants
- `tools/build_root.sh` → **Standalone Balanced** (ROOT+`[OldMan_RIG03]`, 8 children) / **Unbalanced**
  (+`Shaman_PackMule_v1`, 9). Unbalanced confirmed rendering in-game.
- `tools/build_combined.sh` → **Combined Balanced/Unbalanced**: based on AWU-Fix's **clean 11-child**
  dist root (native + 4 weapon grafts) + our carry grafts (12 / 13 children). For players running
  **both** mods; load **above** AllWeaponsUnlockableFix so it wins the ScavGirl-root conflict. Combined
  Unbalanced confirmed in-game (weapons + Pack Mule chain + Carry Capacity all on one tree, winning).
- All four: `retoc verify` + full-mount decode-assert (0 fails, no UnknownPackage).

*Aside:* the AllWeaponsUnlockableFix copy **installed in MO2 is stale** (13-child root, still carries
the pre-Session-2 `OldMan_RIG01` duplicate); its **dist** is the fixed 11-child version. Re-deploy needed.

### Status
- [x] In-game smoke test (Session-1 deep graft **fails**; ROOT graft **works**).
- [x] Diagnose (deep = one-hop; Carry Capacity/Stamina occlusion) + pivot design to ROOT graft.
- [x] Build + in-game-confirm 4 variants (standalone Bal/Unb, combined Bal/Unb); static + decode verify.
- [x] Rewrite README/design-notes to match (deep→ROOT; drop AWU-coexistence claim).
- [ ] **UE4SS-Lua "deluxe"** variant — chain onto native rigs + gate, by editing the live tree at
      runtime (bypasses the one-hop pak limit). Under research.
- [ ] (optional) Nexus upload.

## 2026-07-25 — Session 3: UE4SS rev2, and the MO2 deployment contract

### UE4SS deluxe — rev2 (`f1781d3`)
The first in-game run of the runtime graft **resolved RIG04 but not the borrowed nodes** ("not
resident after LoadAsset"). Root cause was that the two lookups were never the same call: RIG04 came
back from `StaticFindObject(<full object path>)`, while the borrowed nodes were looked up with
`FindObject(<class>, <short name>)`. rev2:

- `resolveNode()` walks the **proven** path first (`StaticFindObject` on the full object path), then
  force-loads by package path, then by full path, and only falls back to `FindObject(class, short)`.
- Consumes `LoadAsset`'s return value instead of discarding it and re-searching.
- Splits the old BORROW/ADD pair into **APPEND** (attach-heads grafted onto RIG04, each carrying its
  full package path) and **CHAIN** (deeper nodes that only need to be resident to render past one hop).
- `validObj()` guards every UObject touch — `LoadAsset` can hand back a bool or a number.
- Adds a one-shot `probe()` logging which globals this UE4SS pin exposes and which nodes are already
  resident, so **one** run separates a load failure from a resolve failure.

**Still not game-verified.** rev2 exists to produce that log. What to read out of `UE4SS.log`: the
`[SCP] api:` line, `FindAllOf(FWSkillDefinition) -> N resident`, and whether
`SD_Skill_OldMan_RIG03_AllowUse` reports `grafted … via <method>` or `UNRESOLVED`.

### MO2 deployment contract
Audited the live MO2 install. The profile-wide state table (which mods, what order, which machine)
is kept **outside this repo**, in the private setup repo — it holds machine names and absolute
paths. What belongs here is this mod's slice:

| MO2 mod | Source of truth | Enabled | Notes |
|---|---|:--:|---|
| `ScavGirlCarryPerks + AWU - Unbalanced` | `dist\ScavgirlCarryPerks-Combined-Unbalanced\` | ✔ | Must sit **above** `AllWeaponsUnlockableFix` in `modlist.txt` (first line = highest priority) — both override the ScavGirl ROOT. |
| `ScavGirlCarryPerks + AWU - Balanced` | `dist\ScavgirlCarryPerks-Combined-Balanced\` | | same ordering rule |
| `ScavGirlCarryPerks - Unbalanced` | `dist\ScavgirlCarryPerks-Unbalanced\` | | standalone; conflicts with AWU |
| `ScavGirlCarryPerks - Balanced` | `dist\ScavgirlCarryPerks-Balanced\` | | standalone; conflicts with AWU |
| `ScavGirlCarryPerks - UE4SS deluxe` | `mods\ScavgirlCarryPerks-UE4SS\` | | Root Builder → `…\Binaries\Win64\ue4ss\Mods\ScavgirlCarryPerks\` |

**Exactly one variant enabled at a time** — standalone / Combined / UE4SS deluxe are alternatives,
not layers (deluxe + any pak ⇒ duplicate Pack Mule).

Findings from the audit:
- All 4 pak variants in MO2 are **hash-identical to `dist/`**.
- The deployed UE4SS `main.lua` was still **rev1** — updated to rev2. Worth internalising: the repo
  moving forward does *not* move the MO2 copy, and a stale deploy costs a full test cycle because you
  diagnose the log of code you already replaced.
- The `AllWeaponsUnlockableFix` install is **not stale** after all — its 3 files are byte-identical to
  the AWU repo's `dist/`. The Session-2 "stale 13-child root in MO2" aside was wrong; what actually
  lingered was an orphan `AllSkills_P.ucas` (no `.pak`/`.utoc` partner, so it never mounted) left by
  AWU's `AllSkills_P` → `AllWeaponsUnlockable_P` rename. Moved to `_attic\`.

### Status
- [x] UE4SS rev2 written + deployed to MO2 (rev1 → rev2).
- [x] MO2 audit + cross-machine state doc (`ForeverWinterModSetup\docs\MO2-STATE.md`).
- [ ] **Run the game and capture the `[SCP]` probe log** — the one thing blocking the deluxe variant.
- [ ] (optional) Nexus upload.
