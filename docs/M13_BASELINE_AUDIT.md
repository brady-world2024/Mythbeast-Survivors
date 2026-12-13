# M13 Baseline Audit

The baseline is merged M12 at `85a1184`, exported into a disposable project and imported with Godot 4.7.2 Standard on macOS. The complete suite recorded 38 suites and 1,346 checks. The required gate recorded 31 suites and 1,020 checks. Both recorded zero failures. These results establish the existing behavior before expanding its coverage.

| Surface | M12 behavior and reproduction |
| --- | --- |
| Hero and slime bodies | The player's radius-16 ground circle and the slime's radius-19 ground circle drove body movement. Sprite bodies and the displayed feet/shadows were offset from those circles. A diagnostic placed the hero and slime so that their authored body artwork was separated. The M12 direct damage path still accepted the attempted enemy hit. The new runtime suite initially recorded two failures out of three checks against M12. |
| Arcane Bolt, Thorn and Crystal Shard | Native circle footprints had radii 8, 5.5, and 6. The visible bolt and thorn cores were drawn approximately 30 logical units above the node. The shard was drawn 15 units above. A contact could therefore depend on a different vertical line from the rendered core. |
| Spirit Blades | A circular physics query sampled an orbiting blade about every other physics tick. The triangle, bevel, transparent background, and travel between poses had no authority. |
| Area and charge attacks | Most radial attacks used the target origin. Several charge and ranged paths used their primitive body game geometry. The precision regression started at 13 checks with eight failures against M12. |
| Feedback and persistence | Enemy flashes and basic effects already existed. Confirmed hit positions, damage and healing readouts, delayed HP trail, low-health edges, a mobile vibration policy, and feedback-specific settings were missing or incomplete. The schema 2 profile already held stable hero/world/difficulty records and audio/comfort settings. |

The work preserves the earlier viewport fix. Arena bounds still expand with the logical viewport, camera shake remains an offset, and the map owns wall and obstacle geometry. [Historical movement fix](TASK_STATUS.md) · [Collision architecture](COLLISION_ARCHITECTURE.md)
