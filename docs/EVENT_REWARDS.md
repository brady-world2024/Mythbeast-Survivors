# Event Rewards

| Discovery | Activation | Outcome |
| --- | --- | --- |
| Mystic Shrine | Choose one currently eligible blessing. | Astral Might adds 12% magic per stack for the run, up to two stacks. Swift Winds adds 10% movement for 35 active seconds and refreshes on reapplication. Vital Bloom restores 25% of maximum HP, capped at missing HP. |
| Risk Altar | Accept Trial of Echoes or leave. Leaving allows return while the altar remains valid. | Defeat one trial elite within 25 active seconds to open a single treasure selection. |
| Hidden Cache | Approach and explicitly interact. | One choice through the existing M9 treasure eligibility and application path. |
| Wandering Spirit | Approach and explicitly interact. | Spirit's Gift increases gem attraction radius by 35% for 30 active seconds. Reapplication refreshes the duration. The spirit visual has its own node beside the hero. |

Astral Might and Arcane Surge are distinct bounded additive sources inside the run multiplier, which combines once with permanent magic. Swift Winds combines additively with Swift Steps inside the temporary factor, preserving permanent speed and normalized input. Vital Bloom needs a living hero with missing health. Spirit's Gift changes attraction reach while preserving gem value, pickup contact, XP thresholds and Healing Sprite.

An altar requires at least 35 active seconds remaining. A short tell gives the player time to prepare. At capacity or on unsafe terrain, the trial retries until the warning budget ends. Combat defeat keeps ordinary XP. The trial opponent is explicitly ineligible for its normal elite chest. Only successful completion queues the trial's separate shared treasure choice. Timeout, death, exit and Boss transition dismiss the encounter and its shots without an award.

Cache and trial offers reuse Ability Boost, Healing Dew, Star Essence Cache, and Arcane Surge with the same eligibility, rank/stack caps and pending Essence balance. Their own offer RNG leaves ordinary treasure outcomes independent. A successfully selected cache settles once through the existing run receipt. Version 2 saves retain their format and contain no event progress, tokens or buffs.

[Temporary effects](../features/player/run_event_effects.gd) · [Trial](../features/events/echo_trial.gd) · [Treasure ledger](../features/progression/treasure_rewards.gd)
