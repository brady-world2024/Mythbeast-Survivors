# M9 Ability Expansion

Whispering Grove has ten base abilities. Arcane Bolt starts at Rank 1 and each of the other nine starts unowned. The default build capacity is six distinct base abilities, including Arcane Bolt. An owned ability can keep gaining ranks up to Rank 5 when the build is full. Evolutions use their own capacity and leave base ranks intact.

[`RunAbilities`](../features/abilities/run_abilities.gd) owns the cap, ranks, and eligibility checks. `base_ability_capacity` is an exported gameplay setting. Increasing it lets a run cover more roles and fit more prerequisites. Decreasing it makes each unlock more consequential and leaves already-owned upgrades eligible. Normal level-ups display up to three distinct eligible cards. The Ability Boost treasure reward draws from the same base-ability eligibility checks and applies exactly one rank. An empty level-up pool clears pending level-up selections so combat can continue. [Skill evolutions](M9_SKILL_EVOLUTION.md)

## Base ability catalog

Rank values below are listed from Rank 1 through Rank 5. Damage values precede permanent and temporary magic bonuses. Distances use logical world units.

| Ability and ID | Category | Rank values and behavior |
| --- | --- | --- |
| [Arcane Bolt](../data/abilities/arcane_bolt.tres) (`arcane_bolt`) | Automatic | Nearest-target projectile. Damage 10 / 13 / 16 / 19 / 22. Fire interval 0.75 / 0.7125 / 0.675 / 0.6375 / 0.6 seconds. Aim range 220 and flight lifetime 1.5 seconds. |
| [Chain Lightning](../data/abilities/chain_lightning.tres) (`chain_lightning`) | Modifier | Jumps from the Arcane Bolt impact. Up to 2 / 2 / 3 / 3 / 4 jumps over 160 / 175 / 175 / 190 / 200 units per jump. Each jump deals 55% / 65% / 75% / 85% / 95% of the effective bolt damage, rounded to the nearest integer. |
| [Flame Aura](../data/abilities/flame_aura.tres) (`flame_aura`) | Automatic | Deals 4 / 6 / 8 / 10 / 12 damage within 100 / 105 / 110 / 115 / 120 units once per second. |
| [Frost Touch](../data/abilities/frost_touch.tres) (`frost_touch`) | Modifier | Arcane Bolt applies a 20% / 25% / 30% / 35% / 40% slow for 1.5 / 1.6 / 1.7 / 1.8 / 2 seconds. The authored speed floor is 40%. |
| [Swift Steps](../data/abilities/swift_steps.tres) (`swift_steps`) | Passive | Adds 8% / 16% / 24% / 32% / 40% movement speed after permanent speed bonuses. |
| [Iron Guard](../data/abilities/iron_guard.tres) (`iron_guard`) | Passive | Blocks 8% / 16% / 24% / 32% / 40% of incoming damage, rounded to the nearest integer. An accepted positive hit always deals at least 1 HP. |
| [Spirit Blades](../data/abilities/spirit_blades.tres) (`spirit_blades`) | Automatic | Orbiting blades damage enemies that contact their hit shapes. See the rank table below. |
| [Meteor Bloom](../data/abilities/meteor_bloom.tres) (`meteor_bloom`) | Automatic | A falling star damages enemies in a marked area after a warning. See the rank table below. |
| [Thorn Volley](../data/abilities/thorn_volley.tres) (`thorn_volley`) | Automatic | Fires a fan of straight-moving thorns toward the closest eligible enemy. See the rank table below. |
| [Healing Sprite](../data/abilities/healing_sprite.tres) (`healing_sprite`) | Passive | A floating companion periodically restores missing HP. See the rank table below. |

## New ability tuning

| Rank | Spirit Blades count, damage, radius, rotation | Meteor Bloom damage, radius, interval | Thorn Volley shots, damage per shot, interval | Healing Sprite HP, interval |
| --- | --- | --- | --- | --- |
| 1 | 2, 8, 70, 180°/s | 24, 65, 7.5 s | 3, 8, 3 s | 4, 12 s |
| 2 | 2, 10, 70, 180°/s | 29, 68, 7.3 s | 3, 10, 3 s | 5, 12 s |
| 3 | 3, 10, 70, 180°/s | 34, 73, 7 s | 5, 10, 3 s | 6, 11 s |
| 4 | 3, 13, 75, 210°/s | 39, 78, 6.6 s | 5, 10, 2.5 s | 7, 10 s |
| 5 | 4, 13, 75, 210°/s | 45, 83, 6.1 s | 7, 10, 2.5 s | 8, 9 s |

**Spirit Blades** queries circular contacts at roughly 30 Hz with a 12-unit hit radius per blade. All blades share a 0.8-second cooldown for each enemy. Upgrading changes the existing orbit controller in place. Purple blades use lightweight trails and reuse the `bolt_impact` cue on contact. [Spirit Blades effect](../features/abilities/spirit_blades.gd)

**Meteor Bloom** picks the enemy with the most living neighbors inside the impact radius. The target must be within 275 units of the player and ties favor the closer enemy. The cast locks a ground position and warns for 0.6 seconds. At impact, each living enemy currently inside the circle receives one hit. An empty search skips the cast and retries shortly. The default is one active meteor including its impact animation. The configurable safety ceiling is four. The descending star and coral warning remain readable with Reduced Effects, and the impact uses `flame`. [Meteor Bloom effect](../features/abilities/meteor_bloom.gd)

**Thorn Volley** aims within 280 units and spreads shots evenly across 30 degrees. Each thorn moves at 320 units per second and expires after 1.5 seconds of flight. A thorn stops on its first collision with a wall or enemy. Thorns share Arcane Bolt's collision and damage code while each weapon owns its impact behavior. Only Arcane Bolt emits the hit event that triggers Chain Lightning and Frost Touch. The volley reuses `bolt_fire` and `bolt_impact`. [Thorn Volley effect](../features/abilities/thorn_volley.gd) · [Shared projectile](../features/combat/projectile.gd)

**Healing Sprite** starts a full healing interval on unlock. Its timer advances during active gameplay. Each pulse checks for missing HP and applies a capped heal through `Health.heal()`. The companion is visual only, with no projectile interception or enemy collision. Successful healing adds a glow and reuses `xp_pickup`. [Healing Sprite effect](../features/abilities/healing_sprite.gd) · [Health](../features/combat/health.gd)

## Damage and lifetime

Permanent progression passes a magic multiplier and a movement multiplier into the hero when the run begins. Arcane Focus adds 5% magic damage per permanent rank, Windstep Boots adds 3% movement speed per permanent rank, and Heartwood Vitality adds 10 starting and maximum HP per permanent rank. New direct magical attacks and Flame Aura use `round(rank damage × permanent magic multiplier × run magic multiplier)`. An aura evolution multiplies its base damage before rounding. Chain Lightning starts with the bolt's already-adjusted damage and applies its own rank ratio and evolution factor. Healing and Iron Guard use their own rank values.

Arcane Surge contributes 0.12 per stack to the run magic multiplier, starting from 1.0. The default two stacks yield 1.24. The modifier uses a named source in `RunAbilities`, which recalculates the current weapon from authored values. Projectiles already in flight and already-marked meteors keep the damage captured when they were fired or cast. The modifier expires when the run stops. [Treasure rules](../data/definitions/treasure_reward_rules.gd)

Regular enemies, elites, and the active Ancient Grove Beast use the same combat target group and health component. Pending meteor impacts and existing projectiles clear when the boss introduction starts. The boss becomes targetable when it enters combat. The next run creates fresh ranks, timers, and controllers. The world pause freezes attack, warning, and healing timers. Victory and defeat stop automatic attacks and remove transient projectiles and active ability controllers.

## Example builds

| Build | Core picks | Strengths and trade-offs |
| --- | --- | --- |
| Storm Mage | Arcane Bolt, Chain Lightning 3+, Frost Touch 3+, then Frozen Storm when offered. Meteor Bloom adds an area attack. | Slows and damages groups that are close enough to chain. Improved Arcane Bolt ranks also strengthen jumps. An isolated boss gives Chain Lightning no secondary target, so direct bolt damage and movement matter. |
| Flame Guardian | Flame Aura 3+, Iron Guard 3+, then Inferno Barrier when offered. Healing Sprite supports the build. | Consistent damage against enemies that crowd the player, plus damage reduction and recovery. Retaliation adds a close-range pulse on surviving a hit. Aura damage depends on staying within range, and the independent retaliation cooldown leaves gaps between pulses. |
| Blade Dancer | Spirit Blades, Swift Steps, and Thorn Volley. Arcane Bolt covers individual targets at range. | Movement helps sweep the orbit through nearby enemies, and thorns cover the approach. Damage depends on spacing and enemy position. A broader spread covers more space while fewer thorns connect with small, distant targets. |

These are optional build priorities within the same level-up pool. Keep a slot open for an unowned evolution prerequisite if pursuing a recipe.

## Extending the catalog

1. Author an [`AbilityDefinition`](../data/definitions/ability_definition.gd) resource in `data/abilities/` with a unique ID, English card text, icon, category, starting rank, rank values, and gameplay limits.
2. For a new automatic effect, attach a focused `effect_script` extending [`AbilityEffect`](../features/abilities/ability_effect.gd). `RunAbilities` creates one controller on unlock and updates it on rank changes. Keep timers, target references, and modifiers in the controller or run state. Share targeting, projectile, health, and status helpers where applicable.
3. Register the resource in the `RunAbilities.catalog`. Use its `projectile_parent` for shots that should clear at the boss introduction and when the run ends. Implement `clear_transient()` for pending effects owned by the controller.
4. Add fixed-step tests using the normal unlock path and real target Health nodes. Check valid and dead targets, rank caps, and pause and end-of-run behavior.

Run the ability tests from the project root with `godot --headless --path . --fixed-fps 60 --script res://tests/smoke/advanced_abilities.gd`. The legacy `tests/smoke/abilities.gd` exercises the original projectile, Chain Lightning, Frost Touch, Aura, Swift Steps, and Iron Guard behaviors.
