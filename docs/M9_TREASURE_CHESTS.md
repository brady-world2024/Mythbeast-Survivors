# M9 Treasure Chests

Whispering Grove awards treasure for defeating Emerald Slime and Royal Fangling. A player opens a chest by walking within 33 world units of it. Each chest offers up to three eligible rewards and grants one choice.

## Drops and pickup

The arena listens to the elite combat death event and checks the variant's `drops_treasure` setting. Enemy health depletion is connected once and guarded by the Survival phase. Removing a living elite at the Boss transition creates no drop. A chest already earned in Survival can still be collected during the Boss encounter.

The chest appears at the elite's last position, clamped to the playable field and the visible band between HUD panels. The arena keeps the closed chest art inside that band when the viewport or HUD changes. Chests have their own world container, so they do not consume XP gem capacity. The pickup ring marks proximity and the chest has no physical blocking body.

The pickup checks the attached player's health and distance during active physics. It locks itself and disables further pickup checks before emitting its collection signal. The arena connects to that signal once and stores the chest ID in the run's queue. The reward remains available even after the chest node finishes its short opening animation and frees itself. Reduced Effects removes the opening animation and the picker fade.

## Reward offers

The arena rolls a chest's offers when that chest reaches the front of the queue. The shared run RNG samples distinct categories without replacement. Set `upgrade_seed` on the arena for deterministic fixtures. The current build and health determine how many cards can be shown.

| Reward | Eligibility and effect |
| --- | --- |
| Ability Boost | Selects one eligible base ability and displays its name, next rank and rank details. Applying the card rechecks that exact rank through the existing upgrade operation. The six-slot capacity and ability rank caps apply. |
| Healing Dew | Requires missing health. Restores 25% of maximum health, rounded to the nearest whole point with a minimum of one. The health component caps the restore at missing health. |
| Star Essence Cache | Adds 10 Star Essence to the current run's pending total. Offers up to the remaining profile capacity after pending caches. The card is omitted at capacity. The payout is included in terminal settlement. |
| Arcane Surge | Adds a 12% run-only magic damage bonus, up to two stacks. The second stack changes the run multiplier to 1.24. Direct magic damage rounds after applying the run and permanent multipliers. Chain Lightning derives its damage from the already adjusted Arcane Bolt hit. |

Evolutions are offered in the normal level-up picker. Ability Boost uses the base-only pool. The chest picker can show one or two cards, and an empty pool consumes the queued interaction without presenting a modal.

## Modal order and cleanup

Whispering Grove owns the gameplay pause for the manual pause menu, choice pickers, and results. Pickup events schedule a single deferred check so XP and chest pickups in the same physics step can both register. A level-up takes priority over queued chests, and chests resolve in pickup order. The arena keeps gameplay paused from the first visible choice through the last pending choice. A manual pause already in effect holds pending choices until Resume. The Boss introduction uses the existing active-play timing and stops advancing during a modal.

The treasure picker uses the existing upgrade card layout with a treasure heading and gold panel styling. The first card press locks the picker. The deferred callback carries the offer version, which changes when the picker is dismissed or repopulated. The arena checks that the selected ID belongs to its current chest offer and consumes the queue entry before applying it. If a reward became ineligible, the arena puts that chest back at the front and rolls its current options.

Victory and Defeat dismiss both pickers, discard unconfirmed choices and remove every chest. The arena stops run abilities and their temporary magic modifiers, and retains the confirmed cache total for settlement retries. Try Again creates a fresh arena. Returning to Main Menu during a run releases the old arena and abandons its pending rewards.

## Star Essence settlement

Selecting a cache updates a run-local ledger. The arena passes the frozen total to `ProgressionService.settle()` on Victory or Defeat, including when the base defeat reward is zero. Difficulty modifies the M5 base reward. The service reserves available profile capacity for confirmed chest rewards, then adds as much of the base reward as fits.

The cache total is part of the outcome checked on a save retry. A failed write leaves the published profile untouched. A successful save records the balance and settled run ID together. Further attempts for the same settled ID cannot award currency. Results show the total earned and the chest portion actually credited when that portion is positive. The persisted save format remains schema version 1.

## Authoring and verification

Tune healing, cache and surge values in [treasure_reward_rules.tres](../data/progression/treasure_reward_rules.tres), or assign a different instance of [TreasureRewardRules](../data/definitions/treasure_reward_rules.gd) to the arena. Set `drops_treasure` on an [elite variant](../data/definitions/elite_variant_definition.gd) to control its drop. The [treasure chest scene](../features/progression/treasure_chest.tscn) exposes its pickup radius. It draws the chest, lock, pickup ring, and sparkles procedurally and reuses the existing purchase and upgrade-confirmation sounds. The default rules apply when the arena has no custom resource assigned.

To add a reward category, give it a stable ID and player-facing English copy, create its card only when eligible, and add its application branch in [treasure_rewards.gd](../features/progression/treasure_rewards.gd). Keep any temporary state on the run-owned reward object or the applicable combat component. Permanent currency should enter the existing terminal settlement.

Run the chest fixture with Godot 4.7.2 Standard from the project directory.

```sh
"${GODOT_BIN:-godot}" --headless --path . --fixed-fps 60 --script res://tests/smoke/treasure_chests.gd
```

The fixture covers a real elite drop, overlapping pickups in one physics step, continuous modal pause, double-press protection, reward eligibility and effects, and duplicate settlement. For rendered and device coverage, use the separate M9 test report.
