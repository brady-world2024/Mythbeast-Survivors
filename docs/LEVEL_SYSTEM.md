# Level System

[Whispering Grove](../data/levels/whispering_grove.tres) is a three-minute offline survival stage followed by the Ancient Grove Beast. A stage resource points to its scene and level definition. Normal is available initially. A recorded Normal victory unlocks Hard. Crystal Caverns remains visible as Coming Soon.

| Active time | Wave | Enemies | Concurrent cap |
| --- | --- | --- | --- |
| 0–60 s | Forest Awakening | Forest Slime | 12 |
| 60–120 s | The Hunt Begins | Forest Slime, Swift Fangling | 20 |
| 120–180 s | Grove Under Siege | Forest Slime, Swift Fangling, Moss Golem | 28 |

[RunTimeline](../features/levels/run_timeline.gd) owns active time, survival waves, the Boss introduction, and the terminal outcome. [WaveSpawner](../features/enemies/wave_spawner.gd) handles regular and elite placement. Scheduled elite encounters reserve one live wave slot when eligible. Pause, level-up, evolution, and treasure selection suspend the simulation clock. See [Elite Enemies](M9_ELITE_ENEMIES.md) for placement deferral and difficulty.

At 180 seconds the arena stops spawning and clears remaining enemies, live projectiles, and pending meteor impacts. The existing introduction holds until the guardian has been visible for 2.4 active seconds. The guardian only joins the combat group after it starts. A treasure chest already earned in Survival remains collectable in the Boss fight. See [Treasure Chests](M9_TREASURE_CHESTS.md) for modal priority and settlement.

The arena uses the centered logical viewport for both meadow coverage and physical walls. It updates the spawner to the same playable bounds after a resize and retains actors, gems, and treasure within their new margins. Closed treasure is placed in the visible band between gameplay HUD panels.

To configure new content, use a [LevelDefinition](../data/definitions/level_definition.gd) for survival duration, waves, elite encounters, Boss scene, and initial settings. Use a [WaveDefinition](../data/definitions/wave_definition.gd) for composition, weighted spawn entries, interval, cap, and stat multipliers. Stage unlocks and permanent rewards are managed by the existing progression service.
