# Combat Architecture

Combat runs at 60 physics ticks per second. The arena owns the pausable world and clears transient combat effects at the boss transition and results. Projectiles and ability timers use the physics step, while camera shake and other cosmetic feedback use presentation time. [Project settings](../project.godot) · [Arena](../features/levels/whispering_grove/whispering_grove.gd)

## Shared combat contracts

| Contract | Behavior |
| --- | --- |
| Target membership | Normal foes, elites, and the active boss belong to `combat_enemies` and expose a child named `Health`. Their visible body registers with `silhouette_bodies`. Death and administrative dismissal remove actors from these groups. The active player exposes a separate projectile target group. |
| Target lookup | `CombatTargets.living_health()` rejects invalid, queued-for-deletion, and depleted targets. `nearest()` and `densest()` select cast targets. `damage_area()` checks the collision-participating artwork against a circle and applies one hit per living group member. |
| Health and incoming hits | `Player.receive_damage()` checks confirmed contact, run state, and the invulnerability window, then applies Iron Guard before calling Health. `Health.damage()` clamps actual HP loss, returns a reason and amounts in `DamageResult`, and emits depletion once. `Health.heal()` returns actual HP restored and requires a living actor. |
| Slow | `EnemyActor.apply_slow()` and the active boss's `apply_slow()` delegate to `SlowStatus`. One movement multiplier is active at a time. The strongest applicable slow wins, an equal slow refreshes its remaining time, and expiry restores full movement speed. Frost Touch provides the shared duration, strength, and speed-floor values. |
| Variants and difficulty | Normal enemy instances apply their authored wave multipliers and the selected difficulty once per spawn. Elite instances reuse their base enemy scene, apply elite variant stats and behavior, and receive difficulty once. The boss has its own authored phase and difficulty modifiers. |

[CombatTargets](../features/combat/combat_targets.gd) · [Health](../features/combat/health.gd) · [Player](../features/player/player.gd) · [SlowStatus](../features/combat/slow_status.gd) · [WaveSpawner](../features/enemies/wave_spawner.gd)

## Attack paths

- **Arcane Bolt, Thorn Volley and Crystal Shard.** Attack selection uses the existing targeting and a visible aim point for player casts. The three weapon cores use the shared `Projectile` sweep. The first World or occupied target contact stops flight, applies at most one hit, and positions a short impact accent. [BasicAttack](../features/combat/basic_attack.gd) · [Projectile](../features/combat/projectile.gd) · [Thorn Volley](../features/abilities/thorn_volley.gd)
- **Chain Lightning and Frost Touch.** Arcane Bolt's hit event starts the existing modifier path. `RunAbilities` tracks the original victim and visited jump targets. Chain hits apply damage through target Health. A jump can apply Frost Touch through the same status interface after Frozen Storm is acquired. [RunAbilities](../features/abilities/run_abilities.gd)
- **Area damage and retaliation.** Flame Aura uses the same radial damage helper as Meteor Bloom and Inferno Barrier's retaliation. Meteor Bloom finds a cluster at cast time, fixes the impact location, then queries the current living targets once when the warning expires. Inferno Barrier reacts to applied damage on a surviving player and starts its own cooldown before the pulse. [Meteor Bloom](../features/abilities/meteor_bloom.gd) · [Evolutions](M9_SKILL_EVOLUTION.md)
- **Orbiting contact.** Spirit Blades tests the drawn blade mask along the orbit with bounded rotational subdivision and a shared per-enemy cooldown. [Spirit Blades](../features/abilities/spirit_blades.gd) · [Collision accuracy and limits](COLLISION_ARCHITECTURE.md)

The arena clears old projectiles and pending meteor marks at the boss introduction. Active ability ownership carries into the boss fight. The player remains the damage entry point for boss attacks. If both the player and boss are defeated in the same physics step, the arena resolves player defeat first. [Boss encounter](../features/bosses/ancient_grove_beast.gd) · [Run timeline](../features/levels/run_timeline.gd)

## Runtime limits and verification

| Workload | Current bound or cost |
| --- | --- |
| Enemy population | Wave budgets are 12, 20, and 28 live enemies. Elites share that budget and Whispering Grove allows one live elite at a time. Each spawn attempt searches at most 16 placements. |
| Repeated lookups | Arcane Bolt can retry a living-group search each ready physics step. Thorn Volley delays an empty search by 0.1 seconds. Meteor Bloom evaluates target density at cast time and delays an empty search by 0.15 seconds. Spirit Blades checks the orbit through each physics tick. |
| Projectile and impact counts | Current Thorn Volley ranks emit up to seven projectiles per cast. Its code caps authored burst size at nine and clamps flight duration to five seconds or less. Both projectile types expire, and the arena removes the effects container's children at transition and terminal cleanup. The default Meteor Bloom configuration allows one active warning or impact. |
| Interactive pickups and visual feedback | The arena consolidates XP into existing gems at the 48-gem cap. Chests use their own container and are bounded by the encounter schedule. `CombatFeedback` keeps up to 24 transient accents and 14 optional enemy bars. Reduced Effects trims cosmetic output. |

[Wave config](../data/levels/whispering_grove.tres) · [CombatFeedback](../features/presentation/combat_feedback.gd)

The matchup suite runs timed player attacks against all six enemy and boss targets. The performance probe exercises seeded combat scenes and reports measured frame intervals, draw calls, node and projectile counts, physics and process peaks, and static memory. Run the probe through a renderer for render performance measurements. [Matchup tests](../tests/smoke/m9_matchups.gd) · [Performance probe](../tests/support/performance_probe.gd)
