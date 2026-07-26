# Carry Capacity is broken in the base game (build 24097213)

**Status: diagnosed 2026-07-25, not fixed. Not caused by this mod.** Reproduced on a fully
de-modded install, on BagMan, who has the perk natively.

**Prior art:** reported on the game's own Steam forum on **2025-10-12** — nine months before this
mod existed — by *Shaman* players on the native perk, with the same symptoms: [“Carry Capacity
Skill not working at all? [BUG]”](https://steamcommunity.com/app/2828860/discussions/0/598540359040066321/)
(menu shows increased capacity, Ready Room / in-game doesn't; "none of my rig parts are full but
still I can't carry more than 67kgs"; "Burden at 100%, dropped some stimpacks... still at 100%").
No developer response in the thread.

This mod's Unbalanced variants graft Shaman's "Carry Capacity" line onto ScavGirl. Nexus reports
said it didn't work. Three sessions were spent looking for the defect in our pak. There isn't one —
the perk is broken upstream, for everyone who buys it.

## What the perk is

`SD_Skill_Shaman_PackMule_v1..v4` (and BagMan's own `SD_Skill_BagMan_PackMule_v1..v5`) apply
`GE_Skill_BagMan_PackMule_v*` — Infinite duration, no tag requirements, no gating, three additive
modifiers on `FWPlayerAttributeSet_SkillTree`, identical across all tiers:

| Attribute | Magnitude |
|---|---|
| `RigVolumeCapacityModifier` | +0.05 |
| `RigWeightCapacityModifier` | +0.10 |
| `RigMaxWeightCapacityModifier` | +0.10 |

All three are **capacity-side**. The attribute set was read out of the shipping exe's reflection
strings (`ForeverWinter-Win64-Shipping.exe`, ~`0x840B1xx`); it contains no attribute that multiplies
item weight. The effect asset is correct and does what the skill description promises.

## Bug 1 — the UI inflates displayed weights

With the perk active, item weights and carried totals are **displayed** scaled by the same modifier.
An Advanced First Aid Kit (`FirstAid_Large`, true weight `1.0`) reads **1.1 kg** with one tier.
Carried totals scale identically, so the fill percentage never moves — a rig at a true 59.4/79.2
(75% full) displays as 71.3/79.2 (90%).

This is why it reads as a placebo: capacity and load appear to rise together and cancel. **They
don't.** Ground truth was established by counting, not reading — with the perk, measurably more
identical items fit in the rig. The capacity increase is real; only the numbers on screen lie.

> Testing note: don't run the count test with First Aid Kits. They're `1.0` weight but `30.0`
> volume, so volume binds first and you'd be measuring the +5% modifier while believing you measured
> the +10% one. Use ammo (`0.011` weight / `0.01` volume, stacks to 1000).

## Bug 2 — the effect is dropped on transition, and that one is a trap

The GE applies at game start and is **not re-applied** after:

- switching characters (Y → X → back to Y), or
- entering a location.

It returns only on a full game restart. So the perk has effectively **never functioned inside a
raid** for anybody.

Worse than absent: pack to the boosted ceiling in the hub, enter a location, and the effect drops
while your load stays — you spawn over-encumbered. Confirmed in-game: an item dropped in-raid could
not be picked back up, because the player was now overweight against the unboosted limit. This is
exactly the original Nexus report ("weight increases in the hub, reverts when you enter a location").

**Player warning until fixed: do not pack past your base capacity in the hub.** Applies to native
BagMan and Shaman players too, not just users of this mod.

## What this rules out

- **Not a graft defect.** Reproduced on vanilla BagMan with zero mods installed.
- **Not asset reachability.** The earlier hypothesis was that our pak shipped one package whose
  imports reached only one hop, leaving the GEs unreachable in-mission
  ([`tools/build_closure.sh`](../tools/build_closure.sh) bundles the whole borrowed subtree — 9
  packages instead of 1). The drop happens on the closure build too, with every GE resident. Dead as
  cause and as mitigation. The closure pak is game-safe and retained for reference; it fixes nothing.
- **Not the tag namespace.** Shaman's nodes carry BagMan's tags natively, so a "foreign" namespace is
  something the base game already ships and is not the discriminator.

## The fix, if we build it

Bug 2 is an application-lifecycle failure, so it can't be fixed by a pak — a pak can only change
assets, and the assets are correct. It needs runtime re-application of the player's owned carry GEs
at the transition seam, which is precisely what
[`mods/ScavgirlCarryPerks-UE4SS`](../mods/ScavgirlCarryPerks-UE4SS) already hooks
(`PlayerController:ClientRestart`).

Done as a standalone mod it would fix Carry Capacity for native BagMan and Shaman as well, not just
our grafted ScavGirl. Bug 1 (display) is cosmetic and separate; fixing bug 2 does not address it.

Both bugs are worth reporting upstream to Fun Dog.

## Credit

Found by community testers, not by us: **Fenix "Oplot"** ran the de-modded BagMan control, designed
and ran the fill-the-rig count test that distinguished "display bug" from "placebo", discovered the
game-restart workaround, and reproduced the in-raid overweight trap. **MxPmH1517** independently
confirmed the displayed-weight inflation on a second install. The original report came from
**4ce0f5pades** on Nexus.
