# Enemy System

`WaveSpawner` uses weighted scene entries, active caps, minimum hero distance, and layer-1 clearance queries. Each stage resource supplies its own wave entries and elite schedule. `EnemyActor` owns health, contact damage, slow processing, defeat and administrative dismissal. The common combat target group lets every hero reuse the same attacks and status handling.

| Caverns enemy | Normal HP | Move speed | Base damage | XP | Combat behavior |
| --- | ---: | ---: | ---: | ---: | --- |
| Crystal Mite | 28 | 95 | 6 | 5 | Chases and applies cooldown-bound contact. |
| Glimmer Bat | 22 | 145 | 7 | 7 | Tracks the hero, telegraphs a locked direction for 0.62 seconds, swoops, then recovers. |
| Geode Sentinel | 85 | 55 | 10 | 12 | Holds distance, checks line of sight, warns for 0.72 seconds, and fires a single swept shard. |

The Sentinel's shot uses the shared projectile lifetime and first-hit sweep, including world blocking and a targeted player hit. Shots expire at their configured lifetime or on impact. Ranged enemies pass damage through the normal player health, guard, talent and invulnerability logic. The arena parents ordinary enemy shots under Effects and removes them on transition.

Prismatic Mite has triple HP and XP with a slight speed increase. Prismatic Sentinel has 2.5× HP, triple XP, a shorter cast interval, and a longer warning. Both deal 1.25× base enemy damage, have authored silhouettes, and feed the shared XP/chest path. Dismissal on a transition grants neither XP nor chest rewards. [Caverns resources](../data/enemies/) · [Elite variants](../data/elites/) · [M9 elite path](M9_ELITE_ENEMIES.md)
