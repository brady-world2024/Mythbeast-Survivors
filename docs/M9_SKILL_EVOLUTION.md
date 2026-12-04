# M9 Skill Evolution

An evolution is a once-per-run level-up choice that enhances an owned base ability. Both prerequisite abilities remain in the build at their current ranks and can continue upgrading. Evolutions have a separate configurable capacity of two, so acquiring one uses the current level-up choice and leaves the six base slots available to base skills.

| Evolution | Required base ranks | Combat effect |
| --- | --- | --- |
| [Frozen Storm](../data/evolutions/frozen_storm.tres) (`frozen_storm`) | Chain Lightning 3+ and Frost Touch 3+ | Chain Lightning jumps deal 15% more damage and apply the current Frost Touch slow to surviving jump targets. |
| [Inferno Barrier](../data/evolutions/inferno_barrier.tres) (`inferno_barrier`) | Flame Aura 3+ and Iron Guard 3+ | Flame Aura deals 15% more damage and has 15% more radius. Surviving incoming damage can trigger a separate 10-base-damage retaliation pulse with a radius of 100 world units and a four-second cooldown. |

## Eligibility and selection

[`EvolutionDefinition`](../data/definitions/evolution_definition.gd) extends the shared ability card metadata with an enhanced ability ID, a map of minimum prerequisite ranks, English recipe text, and combat parameters. [`RunAbilities`](../features/abilities/run_abilities.gd) checks those prerequisites against the current run. It also checks that the hero is alive, the run is active, the enhanced base ability exists, the evolution is enabled, the evolution ID is unique among base abilities, and both the run's evolution capacity and the enhanced ability's own evolution slot are available. Current content permits one acquired evolution per enhanced ability.

`roll_upgrade_choices()` adds every eligible evolution to the normal base-upgrade pool. The service sorts stable IDs and uses the run's `RandomNumberGenerator` to sample up to three cards uniformly without replacement. If the eligible pool has size `N`, a particular eligible evolution appears with probability `min(3, N) / N` in that offer. An evolution may take several level-ups to appear in a larger pool. The same seed and sequence of previous draws reproduce card offers. The arena also uses that generator for treasure offers, so opening a chest can change later level-up draws.

Evolution cards display an icon, a warm accent border, the `EVOLUTION` badge, and the recipe caption in the existing level-up picker. Choosing an offered card rechecks the recipe and consumes one pending XP upgrade after a successful application. Already-acquired recipes leave the pool. An empty pool clears the pending level-up choices. Ability Boost in a treasure chest uses the base-only pool. It can help reach recipe ranks for a later XP level-up.

## Frozen Storm

The existing Chain Lightning hit sequence runs after an Arcane Bolt lands. The original bolt victim remains the arc origin and receives the existing bolt and Frost Touch behavior. Each distinct jump target takes `round(effective bolt damage × Chain Lightning rank ratio × 1.15)`, with a minimum of 1. The existing per-jump range and target count stay in effect. At Chain Lightning Rank 3, for example, an effective 10-damage bolt produces three possible jumps of 9 damage each. The jump damage uses normal target Health and does not emit a new bolt hit, so the sequence has one origin and no recursive chains.

Frost Touch Rank 3 applies a 30% movement slow for 1.7 seconds. Ranks 4 and 5 increase that to 35% for 1.8 seconds and 40% for two seconds. Frozen Storm passes those existing rank values and the 40% movement floor into the shared slow interface. Equal-strength applications refresh duration, and a stronger slow can replace a weaker one. The active Ancient Grove Beast supports the same slow interface. Icy arcs and snowflake marks distinguish the evolution and reuse the `chain` audio cue. [Slow status](../features/combat/slow_status.gd) · [Boss combat](../features/bosses/ancient_grove_beast.gd)

## Inferno Barrier

The original Flame Aura continues ticking once per second. Damage uses `round(aura rank damage × 1.15 × permanent magic multiplier × run magic multiplier)` and the area radius uses `aura rank radius × 1.15`. At Rank 3 with no magic bonuses, the damage becomes 9 and the radius becomes 126.5 units. Iron Guard continues reducing incoming hits according to its rank.

Retaliation listens for `Health.damaged`, which reports positive damage applied after invulnerability and guard checks. The player must still be alive and gameplay unpaused. The effect commits its cooldown before damaging nearby living enemies once through the shared area helper. Retaliation uses `round(10 × permanent magic multiplier × run magic multiplier)` and advances its cooldown only during active gameplay. Invulnerability, lethal hits, and finished runs prevent a pulse. The active aura gains a gold ring. A brief outward wave and the `flame` cue mark retaliation. [Health](../features/combat/health.gd) · [Player damage entry point](../features/player/player.gd) · [Area damage helper](../features/combat/combat_targets.gd)

## Lifetime and authoring

The current player's `RunAbilities` stores acquired recipes. Clearing the survival wave removes temporary presentation and pending impacts while preserving acquired evolutions for the boss fight. Ending the run clears ownership and disables its gameplay effects. The next run builds fresh ranks and eligibility from the authored catalogs. The save profile contains no evolution or other run-only ability state.

Add future recipes as `EvolutionDefinition` resources in `data/evolutions/`. Give each recipe an ID unique across both catalogs, an English caption, an icon, a registered enhanced ability, and explicit minimum ranks. Register new resources in `RunAbilities.evolution_catalog`. The existing Chain Lightning and Flame Aura hooks consume their applicable authored multipliers and effects. An evolution for a different underlying attack, or a new kind of combat modifier, needs a focused hook where that attack already resolves. Keep recursive damage, selection policy, and shared status handling covered by integration tests.

Run `godot --headless --path . --fixed-fps 60 --script res://tests/smoke/evolutions.gd` from the project root. The suite covers prerequisite ranks, seeded offers, one-time selection, capacity, restart, jump limits, Frost Touch, aura bonuses, retaliation, invulnerability, pause, and lethal hits. [Ability catalog and builds](M9_ABILITY_EXPANSION.md)
