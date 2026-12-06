# Content Extension Guide

## Add a character

1. Author a [CharacterDefinition](../data/definitions/character_definition.gd) under `data/characters/` with a stable ID, natural English profile, portrait and visual scene, base stats, starter ranks, unlock cost, and talent data. Register it once in [CharacterRoster](../data/character_roster.gd).
2. Reuse the [shared Player](../features/player/player.tscn) and match the feet origin, directional sprite scale, shadow and outcome expressions. Configure an inherited visual scene when the shared 2D presentation fits. Keep gameplay collision independent of the sprite.
3. Define a focused [CharacterTalent](../features/player/talents/character_talent.gd) when needed. Receive combat events or use a bounded active-play timer. Keep signals, counters and effects within that run, use ordinary damage and status helpers, and release optional modifiers on stop.
4. Use the existing starter and rank validation. A starter must provide usable offense and the initial distinct abilities must stay within capacity.
5. Exercise the new hero's starting and upgraded combat, pause and cleanup, gallery presentation, unlock transaction, profile validation, and stage/restart integration.

The roster supplies the same IDs to selection, stage setup, purchases and save validation. The shell has no per-character movement or difficulty branch. Extra unlock requirement types need an explicit progression rule if added later.

## Reuse the current stage contract

A new stage should accept the application run configuration before it enters the tree, configure its Player before child readiness, and use the existing terminal settlement API once. The progression service binds the chosen character and difficulty to the run ID. Reuse level and boss components through their authored metadata and combat interfaces. For the current stage see [Level System](LEVEL_SYSTEM.md) and [Combat Architecture](COMBAT_ARCHITECTURE.md).

## Extend abilities and rewards

New ability, elite and reward behavior belongs in the existing focused systems. Character starter and talent tuning stays in the relevant hero definition. Keep additional save data versioned and upgrade old snapshots without dropping unrelated progression. [Ability system](ABILITY_SYSTEM.md) · [Elite enemies](M9_ELITE_ENEMIES.md) · [Treasure chests](M9_TREASURE_CHESTS.md) · [Save system](SAVE_SYSTEM.md)
