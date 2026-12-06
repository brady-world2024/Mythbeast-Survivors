# Level System

[Whispering Grove](../data/levels/whispering_grove.tres) and [Crystal Caverns](../data/levels/crystal_caverns.tres) both run for three minutes before their guardian encounters. A stage resource points to its scene and level definition. Progression starts with Grove Normal and makes the next stage and stage-specific difficulties available from saved clear records. [Caverns waves and progression](CRYSTAL_CAVERNS.md) · [Difficulty system](DIFFICULTY_SYSTEM.md)

## Whispering Grove waves

| Active time | Wave | Enemies | Concurrent cap |
| --- | --- | --- | --- |
| 0–60 s | Forest Awakening | Forest Slime | 12 |
| 60–120 s | The Hunt Begins | Forest Slime, Swift Fangling | 20 |
| 120–180 s | Grove Under Siege | Forest Slime, Swift Fangling, Moss Golem | 28 |

[RunTimeline](../features/levels/run_timeline.gd) owns active time, survival waves, the Boss introduction, and the terminal outcome. [WaveSpawner](../features/enemies/wave_spawner.gd) handles regular and elite placement. Scheduled elite encounters reserve one live wave slot when eligible. Pause, level-up, evolution, and treasure selection suspend the simulation clock. See [Elite Enemies](M9_ELITE_ENEMIES.md) for placement deferral and difficulty.

At 180 seconds the arena stops spawning and clears remaining enemies, live projectiles, pending meteor impacts, and any environmental hazards. The introduction holds until the guardian has been visible for its authored duration, 2.4 seconds for Grove and 2.5 for Caverns. The guardian joins the combat group when it starts. An earned Survival chest remains collectable in the Boss fight. [Treasure chests and modal priority](M9_TREASURE_CHESTS.md)

The arena uses the centered logical viewport for environment coverage and physical walls. It updates the spawner and guardian to the same limits after resizing and retains actors, gems, and treasure within their new margins. Treasure and environmental warnings use the visible band between gameplay HUD panels.

A [LevelDefinition](../data/definitions/level_definition.gd) holds environment, survival duration, wave and elite data, hazards, Boss scene, and music mood. [WaveDefinition](../data/definitions/wave_definition.gd) holds weighted spawn entries, interval, cap, and stat multipliers. [World expansion guide](WORLD_EXPANSION_GUIDE.md)

An optional `event_pool` adds discoveries to a level. Its windows use active time, and Boss introduction stops future events and dismisses the active trial. The same playfield geometry serves both worlds. [Event definitions](EVENT_DEFINITIONS.md)
