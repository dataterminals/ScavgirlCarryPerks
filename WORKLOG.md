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

## 2026-07-25 — Session 4: the Carry Capacity bug is the game's, not ours

A Nexus report (2026-07-24, **4ce0f5pades**) said the carry-weight perk upgrades but "the weight
only increases while you're standing in the hub — when you enter a location it reverts." Chased it
to ground. **Full write-up: [`docs/carry-capacity.md`](docs/carry-capacity.md).** Summary:

**The perk is broken in the base game.** Reproduced on a fully de-modded install on **BagMan**, who
has the line natively. Two distinct vanilla bugs:
1. **Display** — item weights and carried totals render scaled by the capacity modifier, so fill %
   never moves and the perk looks like a self-cancelling placebo. It isn't; counting items proves
   capacity really rises.
2. **Lifecycle** — the GE is dropped on character switch *and* on raid entry, returning only on a
   full game restart. So it has never worked inside a raid. And it's a **trap**: pack to the boosted
   ceiling in the hub, load into a location, and you're over-encumbered — a tester dropped an item
   in-raid and could not pick it back up.

**Our pak was never at fault.** The Session-2 ROOT graft does exactly what it should.

### The closure detour (built, verified, obsolete)
Before the vanilla repro landed, the leading hypothesis was asset reachability: our container ships
**one** package whose import table reaches one hop (`Shaman_PackMule_v1`), leaving v2..v4 and all
four GEs two hops out. Built [`tools/build_closure.sh`](tools/build_closure.sh) — stages the
borrowed subtree (4 Shaman nodes + 4 BagMan GEs) alongside the ROOT, **9 packages instead of 1**,
with a hard assert on the staged asset count.

Verified via a hardlink mount of the game paks + our pak (no writes to the install): 76,598 files
mounted, 24 PackMule assets decoded, **0 failures**, and all 8 repackaged assets — including the
Blueprint-derived GEs surviving the legacy→zen round trip — decode **identical to vanilla**. ROOT
binds with 9 children.

**Then a tester reproduced the drop on the closure build itself, with every GE resident.** So
reachability is dead as cause *and* as mitigation. The script and its verification are kept: the pak
is game-safe and the technique is sound, it just doesn't fix this. Not shipped, not in `dist/`.

### Corrections to earlier sessions
- `docs/design-notes.md` claimed the Shaman line was "a character-agnostic owner buff (+5% weight &
  volume each)". Both halves wrong: the tag is `PlayerSkill.**BagMan**.PackMule.v*` (another
  character's namespace), and the effect is +0.05 volume / +0.10 weight / +0.10 max-weight capacity.
  Fixed.
- Of 143 skill nodes, only 8 borrow another character's namespace — all 8 in Shaman's tree (her
  PackMule nodes carry BagMan's tags; her SprintingExpert nodes carry ScavGirl's). Cross-tree tag
  reuse is a base-game pattern, not something our graft invented.
- Rig capacities are now groundable from data: `BackpackRigDataV2` (rig → `ExtraContainerData` →
  `DefaultContainerRow`) × `InventoryContainerData` (`WeightCapacity` / `MaxWeightCapacity` /
  `VolumeCapacity`). `RIGBUILDS_04_Large_MoreContainers_Gundang` sums to exactly **79.2**, matching a
  tester's Pack Mule screenshot. Dangle-slot capacity isn't parsed yet, so some totals don't
  reconcile — unresolved, low stakes.

### Status
- [x] Diagnose the Nexus report → **base-game bug, two of them**; documented in `docs/carry-capacity.md`.
- [x] Closure build + full-mount verification (obsolete as a fix; retained).
- [ ] **Page note + player warning** — don't pack past base capacity in the hub until fixed. Affects
      native BagMan/Shaman players too.
- [ ] **UE4SS re-applier** — re-apply owned carry GEs on `ClientRestart` (the seam rev2 already
      hooks). Fixes bug 2 for grafted ScavGirl *and* native BagMan/Shaman. Still blocked on one
      launch producing the `[SCP]` probe log.
- [ ] Report both bugs upstream to Fun Dog.
- [ ] (optional) Nexus upload.

## 2026-07-31 — Session 5: patch 24479102 verification (no rebuild needed)

Checked all four shipped variants against live build `24479102`. **Nothing is broken; nothing was
rebuilt.** This entry exists so the next patch does not re-derive the reasoning.

### Override surface is one asset

`retoc list` on each pak: every variant ships **exactly one package**, all sharing package ID
`e2129fe5f6accc68` = `SD_Skill_EarlyAccess_ScavGirl_ROOT`. The Combined variants do not ship a
second asset — AWU's ScavGirl weapon grafts are merged into the same ROOT. Notably **no
`WeaponsDetailsData` override**, which is why this mod is structurally immune to the stale
`DataAsset` pointer break that took out `AllWeaponsUnlockableFix` on this same patch.

### Two exposures, both checked

This is a whole-asset ROOT override that *references* nodes in other characters' packages, so a
patch can break it two ways:

1. **A referenced node moves** → the graft dangles and the branch stops rendering.
2. **The devs add a native node to her ROOT** → our frozen override silently reverts it.

Both now checked by `tools/verify_build.sh`, against a filelist regenerated from the live game
each run. Results:

| Variant | refs checked | dangling | base children | shipped | native dropped |
|---|---|---|---|---|---|
| Balanced | 9 | **0** | 7 | 8 (+1) | **0** |
| Unbalanced | 10 | **0** | 7 | 9 (+2) | **0** |
| Combined-Balanced | 13 | **0** | 7 | 12 (+5) | **0** |
| Combined-Unbalanced | 14 | **0** | 7 | 13 (+6) | **0** |

Each variant adds exactly its designed grafts and drops nothing.

### The near-miss worth recording: `OldMan` -> `Oldman`

Build 24479102 renamed the directory `ActiveCharacters/OldMan/` to `ActiveCharacters/Oldman/` —
all 27 assets, one of the ~924 case-only renames in this patch. Our paks have `OldMan` (capital M)
baked into `SD_Skill_OldMan_RIG03_AllowUse`'s reference, built pre-patch.

It resolves anyway, and this was **measured, not assumed**: `verify_softrefs.py` lowercases both
sides, so its pass alone would only have proved the tool ignores case. The decisive evidence is
that decoding each pak in a full game mount produced **0 null `ChildSkills` and 0
`/Engine/UnknownPackage.UnknownExport`** — the documented signature of a failed import (see
`AllWeaponsUnlockableFix/WORKLOG.md`, the Trees session). The graft binds. Consistent with UE5
hashing `FPackageId` from the lowercased package name.

Do not "fix" the casing in the build scripts. It is not broken, and the reference is regenerated
from the live base on any rebuild anyway.

### Tooling added

- `tools/verify_softrefs.py` — ported from `AllWeaponsUnlockableFix` (mod-agnostic by design).
- `tools/verify_build.sh` — runs both checks over all four variants. The reversion check is new
  code, so it was **negative-tested**: fed a dump with one native child deliberately removed, it
  reports the exact dropped path and exits 1. Every branch has fired, not just the passing one.

### Build scripts were dead on this machine

All six `build_*.sh` hardcoded `D:/` paths — written on the other client. `D:` exists here but
holds neither the repo nor the game, so **every build script failed instantly**. Nobody noticed
because this mod did not need a rebuild. It would have been discovered mid-emergency on the first
patch that did.

Rewritten as `${VAR:-H:/...}` so they are env-overridable and default to paths that resolve here.
`RETOC` now defaults to `AllWeaponsUnlockableFix/tools/retoc/retoc.exe` (0.1.5) because the
previously-referenced `HeavyRifleRebalanceFix/tools/retoc/` copy is not present on this machine.
All six pass `bash -n` and all five default paths resolve — but **no full build was re-run**, since
rebuilding would overwrite verified `dist/` artifacts for no benefit. The next actual rebuild is
the real test.

### Status
- [x] Verify all four variants against 24479102 — clean, no rebuild needed.
- [x] Port `verify_softrefs.py`; add `verify_build.sh` with a negative-tested reversion check.
- [x] Un-break the build scripts (D: -> H:, env-overridable).
- [ ] **In-game test on 24479102** — static verification is not play. Not urgent: all 5 variants
      are disabled in MO2 and the mod is unreleased.
- [ ] Everything else from Session 4 (page warning, UE4SS re-applier, upstream report) is unchanged.

### Addendum, same day: the "SCP needs an update for the newest AWU" reports

Community reports said SCP "may need an update to work with the newest version of AWU". Traced.
**The defect was in AWU, not here:** its patch-rebase rebuild resurrected the two carry grafts its
own Session 2 had removed from ScavGirl's root (`SD_Skill_Shaman_PackMule_v1` +
`SD_Skill_OldMan_RIG01_AllowUse` — the upstream #110 slip), because that fix lived in the built
artifact while `build_fix.sh` re-pulled roots from upstream. Fixed on their side same day
(`AllWeaponsUnlockableFix` `d12007d`): stripped in the build, graft sets asserted per root.

What that means for this repo:

- **No SCP rebuild needed, still.** The morning verification stands. SCP-Combined's 4 weapon
  grafts are identical to both AWU variants' ScavGirl weapon set, so Combined remains
  design-compatible with AWU regular *and* AWU Trees.
- With the regressed AWU, anyone running AWU + SCP-Combined had two mods fighting over her ROOT,
  one carrying the buggy wholesale carry chain (duplicate "Equip Runner" included) — a plausible
  source of the reports regardless of which pak won the collision.
- **Open, launch-gated: who wins the ScavGirl-ROOT collision in-game.** Both paks override the
  same FPackageId. If AWU wins, SCP-Combined contributes nothing (no carry branch — "SCP not
  working" verbatim); if SCP wins, both mods' features render. A decoder-mount experiment produced
  an order that contradicts the game's believed later-alphabetical rule, so the decoder is **not**
  a model of the game here. Launch checklist: enable AWU regular + SCP-Combined-Balanced, open
  ScavGirl's tree, look for the RIG03 branch (SCP won) vs no carry branch (AWU won), and confirm
  no duplicate "Equip Runner" either way now that AWU is fixed.

### Correction, minutes later: SCP **is** on Nexus

Sylvia confirms SCP was uploaded — the "[ ] (optional) Nexus upload" box above was stale, and this
log misled the interop analysis. Two consequences:

1. **The AWU carry-graft regression cannot be what the reporters are hitting.** That build never
   left this machine (caught pre-upload, MO2-only, profile-disabled). The previous addendum
   over-attributed; struck.
2. The reporters are running **Nexus AWU (pre-patch files) + Nexus SCP** on game build 24479102.
   Honest candidate causes, in likelihood order:
   - **The base-game Carry Capacity bug** (documented in `docs/carry-capacity.md`: the effect is
     dropped on location entry, reproduced modless on native BagMan). To a user this reads exactly
     as "the mod stopped working" — and the page warning about it is still an open TODO above. If
     the reporters run Unbalanced / Combined-Unbalanced, this is the prime suspect.
   - **The ScavGirl-ROOT collision** with AWU, if AWU's pak wins mount order on their setup — the
     carry branch would simply not render. Launch-gated to resolve; still open.
   - **Pre-patch AWU's broken table** (dead DataAsset pointers → customization UI broken) making
     the whole combo look broken, with SCP blamed by association.

Needed to close this out: the actual report wording + which SCP variant the reporters run, and the
SCP / AWU Nexus page numbers — none of which are recorded anywhere in these repos.
