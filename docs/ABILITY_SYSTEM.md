# Ability System

[`RunAbilities`](../features/abilities/run_abilities.gd) is a child of the player scene. It owns the current build, the seeded offer pool, effective weapon values, and the runtime controllers for unlocked automatic effects. The stage requests cards and submits selected IDs through this same interface. [Rank tables and example builds](M9_ABILITY_EXPANSION.md) · [Evolution recipes](M9_SKILL_EVOLUTION.md)

## Data and runtime

| Asset or object | Responsibility |
| --- | --- |
| [`AbilityDefinition`](../data/definitions/ability_definition.gd) | Stable ID, English display metadata, icon, category, availability, maximum rank, rank values, offensive starter eligibility, optional ability dependency, fixed limits, and an optional effect script. `value_at()` reads one authored value and `describe_rank()` formats the card detail. |
| [`EvolutionDefinition`](../data/definitions/evolution_definition.gd) | Shares the card metadata and adds a recipe, an enhanced ability ID, and effect parameters. The resource describes the recipe. `RunAbilities` owns whether the player has acquired it. |
| [`WeaponDefinition`](../data/definitions/weapon_definition.gd) | Projectile scene, damage, cadence, range, speed, and lifetime. The runtime derives a fresh Arcane Bolt weapon from the authored weapon and effective rank. |
| [`AbilityEffect`](../features/abilities/ability_effect.gd) | Small Node2D base for per-run effects. Provides rank values, hero health, the magic damage calculation, the stage-owned projectile parent, and a transient cleanup hook. |

Resource paths live under `data/abilities/`, `data/evolutions/`, and `data/weapons/`. The exported `catalog`, `evolution_catalog`, `base_ability_capacity`, and `evolution_capacity` on `RunAbilities` configure the player's options. The two default caps are six base abilities and two evolutions. The effective maximum base rank is the smaller of `max_rank` and the number of authored rank rows. Starter ranks come from the selected CharacterDefinition and count toward the same cap. Arcane Bolt starts on Aster. Once acquired, its Chain Lightning and Frost Touch modifiers become eligible for any hero. [Character System](CHARACTER_SYSTEM.md)

## Public entry points

| Caller | API and contract |
| --- | --- |
| Player setup and movement | `initialize_loadout(loadout)` initializes authored starter ranks once. `set_magic_multiplier(multiplier)` derives the shared effective weapon after applying permanent magic. `movement_speed(base_speed)` applies Swift Steps to the supplied speed. `damage_after_guard(incoming)` applies Iron Guard and temporary guard sources to a hit accepted by the player. |
| Automatic attack | `bolt` holds the current effective `WeaponDefinition` after the run learns Arcane Bolt. Arcane Bolt connects its `enemy_hit` signal to `on_bolt_hit(enemy, origin, bolt_damage)` for the existing Frost Touch and Chain Lightning path. |
| XP level-up | `roll_upgrade_choices(rng, count)` samples eligible base and evolution cards. The arena verifies the offered ID, then calls `apply_evolution(id)` or `apply_upgrade(id)`, both of which recheck eligibility. The arena consumes an XP choice on success. |
| Ability Boost | `roll_choices(rng, count)` returns eligible base upgrades. `apply_upgrade(id)` performs the same rank and capacity checks as a level-up. |
| Queries | `definition_for(id)`, `rank_of(id)`, and `can_upgrade(id)` inspect the base build. `can_evolve(id)` checks a recipe and `has_evolution(id)` checks runtime ownership. `is_active()` checks for a living player and a run that has not stopped. The arena can apply authorized selections while the world is paused. |
| Temporary damage bonuses | `set_run_magic_bonus(source, bonus)` replaces that source's contribution. Passing zero clears it. `magic_damage(base_damage)` combines authored damage with the permanent factor and the additive run bonus factor, then rounds once. |
| Arena lifecycle | Assign `projectile_parent` to the arena effects container. `clear_transient_effects()` clears pending impacts and presentation for encounter transitions. `stop()` ends processing, removes controllers, and clears evolution and damage bonus ownership. |

## Extension path

1. Add an `AbilityDefinition` with a unique stable ID and complete rank data, then register it in the player's catalog. Keep card descriptions aligned with the real effect and preview long values in portrait layout.
2. For an automatic effect, derive from `AbilityEffect`. `RunAbilities` initializes one controller on unlock and calls `set_rank()` on upgrades. Put countdowns and other mutable state on the controller and use the shared combat helpers. A controller or projectile should process with the pausable world.
3. For a recipe, add an `EvolutionDefinition` and register it in the evolution catalog. Existing Chain Lightning and Flame Aura hooks accept the authored modifiers. New effect types need a hook in the existing combat action where the effect resolves.
4. Make projectiles short-lived. Add `clear_transient()` for pending impacts or effect-owned presentation that should disappear at a wave-to-boss transition. Verify pause, intended hits, rank/cap limits, and clean restart in the ability and evolution suites. [Combat contracts](COMBAT_ARCHITECTURE.md) · [Ability tests](../tests/smoke/advanced_abilities.gd) · [Evolution tests](../tests/smoke/evolutions.gd)
