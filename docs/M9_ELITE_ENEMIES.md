# M9 Elite Enemies

Whispering Grove introduces two elite variants of its original enemies.

| Elite | Survival time | Normal HP / damage / speed / XP | Hard HP / damage / speed / XP | Attack |
| --- | --- | --- | --- | --- |
| [Emerald Slime](../data/elites/emerald_slime.tres) | 45 s | 90 / 10 / 72 / 15 | 113 / 12 / 75.6 / 15 | A visible 0.32 s contact wind-up. Leaving contact range cancels the hit. |
| [Royal Fangling](../data/elites/royal_fangling.tres) | 125 s | 50 / 8 / 154 / 21 | 63 / 9 / 161.7 / 21 | A 0.72 s warning points along its committed lunge. The existing lunge distance and recovery give the player time to sidestep and respond. |

Movement uses logical world units per second. Each variant combines the base enemy definition with its authored multipliers and the chosen difficulty once. Regular wave stat changes apply only to regular enemies. XP uses the variant's reward multiplier without the Hard damage or health adjustment.

The crystal-crested slime and crowned fangling use original derived SVG art, tinted ground markers, outlines, and a visible health marker. The game reuses a short sound from the current SFX pool on elite arrival without changing the survival music. Existing hit, defeat, and sparkle feedback shares the same combat systems. Reduced Effects keeps attack warnings and identity markers readable.

## Scheduling and rewards

The [Grove level resource](../data/levels/whispering_grove.tres) defines both encounters and a limit of one active elite. The [WaveSpawner](../features/enemies/wave_spawner.gd) uses normal placement queries and enforces the current wave cap, including the elite. It reserves one slot for a due encounter while placement and capacity permit, retries placement at most every 0.25 active seconds, and skips an event after its eight-second deferral window. A previous elite can occupy the elite slot and prevent the next spawn if it survives that entire window.

The arena listens for each tracked enemy's health depletion once. A real elite defeat increments the regular and elite run counters, grants its XP drop, and signals the treasure system. Administrative clear at Boss introduction or after the run never dispatches a defeat. See [Treasure Chests](M9_TREASURE_CHESTS.md).

## Extending encounters

1. Create an [EliteVariantDefinition](../data/definitions/elite_variant_definition.gd) with a stable ID, English name, compatible enemy scene, texture, marker color, visual scale, spawn radius, multipliers, warning duration and drop setting.
2. Add an [EliteEncounterDefinition](../data/definitions/elite_encounter_definition.gd) to the level resource with a schedule time and deferral window. Choose the intended concurrency limit on the level.
3. Leave shared health, slow, collision, and reward ownership in [EnemyActor](../features/enemies/enemy_actor.gd). A new attack pattern belongs in its own enemy behavior, while a variant that only changes stats can reuse an existing scene.
4. Cover phase transition, active caps, Normal/Hard stats, and single death dispatch with [elites.gd](../tests/smoke/elites.gd).
