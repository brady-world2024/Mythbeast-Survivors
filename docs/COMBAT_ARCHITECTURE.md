# Combat Architecture

Combat runs at 60 physics ticks per second. The arena owns the pausable world and clears transient combat effects at the boss transition and results. Projectiles and ability timers use the physics step, while camera shake and other cosmetic feedback use presentation time. [Project settings](../project.godot) · [Arena](../features/levels/whispering_grove/whispering_grove.gd)

## Shared combat contracts

| Contract | Behavior |
| --- | --- |
| Target membership | Normal foes, elite variants, and the active Ancient Grove Beast belong to `combat_enemies` and expose a child named `Health`. The dormant boss joins the group when combat begins. Death and administrative dismissal remove actors from combat. |
| Target lookup | `CombatTargets.living_health()` rejects invalid, queued-for-deletion, and depleted targets. `nearest()` checks squared range and an optional visited list. `densest()` chooses a target at cast time by nearby living population. `damage_area()` checks target centers inside a circle and applies a hit once per living member of the group snapshot. |
| Health and incoming hits | `Health.damage()` clamps damage to current HP and signals health change, actual applied damage, then depletion when applicable. `Health.heal()` caps healing at maximum HP and requires a living actor. Enemy attacks enter through `Player.receive_damage()`, which checks the 0.45-second Grove Keeper invulnerability window before applying Iron Guard and passing damage to Health. |
| Slow | `EnemyActor.apply_slow()` and the active boss's `apply_slow()` delegate to `SlowStatus`. One movement multiplier is active at a time. The strongest applicable slow wins, an equal slow refreshes its remaining time, and expiry restores full movement speed. Frost Touch provides the shared duration, strength, and speed-floor values. |
| Variants and difficulty | Normal enemy instances apply their authored wave multipliers and the selected difficulty once per spawn. Elite instances reuse their base enemy scene, apply elite variant stats and behavior, and receive difficulty once. The boss has its own authored phase and difficulty modifiers. |

[CombatTargets](../features/combat/combat_targets.gd) · [Health](../features/combat/health.gd) · [Player](../features/player/player.gd) · [SlowStatus](../features/combat/slow_status.gd) · [WaveSpawner](../features/enemies/wave_spawner.gd)

## Attack paths

- **Arcane Bolt and Thorn Volley.** `BasicAttack` targets the closest living enemy when the effective bolt cooldown reaches zero. Thorn Volley uses the same targeting method and a bounded fan. Both use the same `Projectile` movement and collision implementation. Direction, damage, speed, and lifetime are captured at launch. Projectiles occupy collision layer 4 and test the World and Enemy layers. The first collision disables motion and collision, applies at most one enemy hit, and leaves a brief 0.18-second impact visual. A projectile that reaches its flight limit queues itself for removal. [BasicAttack](../features/combat/basic_attack.gd) · [Projectile](../features/combat/projectile.gd) · [Thorn Volley](../features/abilities/thorn_volley.gd)
- **Chain Lightning and Frost Touch.** Arcane Bolt's hit event starts the existing modifier path. `RunAbilities` tracks the original victim and visited jump targets. Chain hits apply damage through target Health. A jump can apply Frost Touch through the same status interface after Frozen Storm is acquired. [RunAbilities](../features/abilities/run_abilities.gd)
- **Area damage and retaliation.** Flame Aura uses the same radial damage helper as Meteor Bloom and Inferno Barrier's retaliation. Meteor Bloom finds a cluster at cast time, fixes the impact location, then queries the current living targets once when the warning expires. Inferno Barrier reacts to applied damage on a surviving player and starts its own cooldown before the pulse. [Meteor Bloom](../features/abilities/meteor_bloom.gd) · [Evolutions](M9_SKILL_EVOLUTION.md)
- **Orbiting contact.** Spirit Blades samples the Enemy physics layer using a reusable circle query. It validates enemy membership and living health before damage, and applies a single per-enemy cooldown across all blades. Physical contact lets the boss's larger footprint participate naturally. [Spirit Blades](../features/abilities/spirit_blades.gd)

The arena clears old projectiles and pending meteor marks at the boss introduction. Active ability ownership carries into the boss fight. The player remains the damage entry point for boss attacks. If both the player and boss are defeated in the same physics step, the arena resolves player defeat first. [Boss encounter](../features/bosses/ancient_grove_beast.gd) · [Run timeline](../features/levels/run_timeline.gd)

## Runtime limits and verification

| Workload | Current bound or cost |
| --- | --- |
| Enemy population | Wave budgets are 12, 20, and 28 live enemies. Elites share that budget and Whispering Grove allows one live elite at a time. Each spawn attempt searches at most 16 placements. |
| Repeated lookups | Arcane Bolt can retry its living group search each ready physics step. Thorn Volley delays an empty search by 0.1 seconds. Meteor Bloom evaluates pairwise target density only when looking for a cast and delays an empty search by 0.15 seconds. Spirit Blades samples contact at roughly 30 Hz. |
| Projectile and impact counts | Current Thorn Volley ranks emit up to seven projectiles per cast. Its code caps authored burst size at nine and clamps flight duration to five seconds or less. Both projectile types expire, and the arena removes the effects container's children at transition and terminal cleanup. The default Meteor Bloom configuration allows one active warning or impact. |
| Interactive pickups and visual feedback | The arena consolidates XP into existing gems at the 48-gem cap. Chests use their own container and are bounded by the encounter schedule. `CombatFeedback` keeps up to 24 transient accents and aggregates nearby hits on the same actor within 0.13 seconds. Reduced Effects trims cosmetic output. |

[Wave config](../data/levels/whispering_grove.tres) · [CombatFeedback](../features/presentation/combat_feedback.gd)

The matchup suite runs timed player attacks against all six enemy and boss targets. The performance probe exercises seeded combat scenes and reports measured frame intervals, draw calls, node and projectile counts, physics and process peaks, and static memory. Run the probe through a renderer for render performance measurements. [Matchup tests](../tests/smoke/m9_matchups.gd) · [Performance probe](../tests/support/performance_probe.gd)
