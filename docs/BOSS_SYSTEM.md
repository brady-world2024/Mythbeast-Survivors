# Boss System

`BossActor` supplies per-run difficulty scaling, the combat target lifecycle, slow status, phase signaling, and one-shot defeat. Ancient Grove Beast and Prismheart Guardian keep their own attack control and visuals. The shared arena instantiates the level's Boss scene, verifies its footprint can spawn, waits for the authored visible introduction, and then starts combat with the selected hero. The HUD subscribes to health and phase changes.

| Prismheart attack | Base damage | Warning | Player response |
| --- | ---: | ---: | --- |
| Crystal Lance | 14 | 0.75 s directional lane | Step sideways. Its direction locks and solid terrain stops the shard. |
| Shardfall | 12 | 0.90 s circles | Move out of the marked ground. Up to three valid locations are chosen and each cast can damage the hero once. |
| Resonance Burst | 16 | 1.00 s sector preview | Move into the cyan-edged opening or beyond the ring's reach. One wave expands per cast and can damage a hero once. |

The guardian has 675 base HP. Phase 1 alternates Lance and Shardfall where geometry permits. At half HP it cancels the current attack, transforms once, then cycles Resonance Burst, Lance, and Shardfall, with faster approach and shorter cooldown. Ring damage and rendering use the same angular gap and wave width. Attack and recovery durations follow active gameplay time. On resize Prismheart cancels a live warning or projectile whose geometry could become stale. Defeat removes pending attacks, and the arena settles a win after confirming the hero survived the terminal physics step.

Grove Stomp and Shardfall compare their visible effect disks with occupied pixels in the hero's current pose at impact. Forest Charge locks its direction during the warning, which shows the active Beast pose along the route. The Beast's active sprite uses a swept body test and the first blocking contact ends the charge.

Crystal Lance previews the sweep of the shard's occupied core at its flight height. Its projectile uses that same core for damage contacts. Resonance Burst evaluates the radial band crossed during each physics step against the hero's current silhouette. A hero whose entire silhouette stays inside the cyan opening is safe. The two circles use their authored radii and the wave preserves its authored opening and width across reduced effects settings.

[BossActor](../features/bosses/boss_actor.gd) · [Ancient Grove Beast](../features/bosses/ancient_grove_beast.gd) · [Prismheart Guardian](../features/bosses/prismheart_guardian.gd) · [Boss definition](../data/bosses/prismheart_guardian.tres)
