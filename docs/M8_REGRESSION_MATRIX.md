# M8 Regression Matrix

The baseline gate and complete existing suite ran on Godot 4.7.2 Standard after the numeric version was advanced. They passed 97 and 421 assertions respectively. Logs are in `build/m8/logs/`. Integration fixtures can advance the timeline or inject damage. See the [device matrix](M8_DEVICE_MATRIX.md) for native play evidence.

| Milestone | Checks | Evidence |
| --- | --- | --- |
| M0 | Main Menu, Settings, Credits, English UI, portrait routing and transitions | `foundation.gd`, `mobile_ux.gd`, configured boot, content scan and recorded device captures |
| M1 | Keyboard and touch, floating stick, diagonal normalization, release, interrupted gestures, pause and resume | `movement.gd`, `mobile_ux.gd`, native swipe and lifecycle check |
| M2 | Nearest eligible target, automatic bolt, projectile lifetime, damage, enemy death, health, Game Over, Retry | `combat.gd`, `enemy_ai.gd`, `survival.gd` |
| M3 | XP drops and collection, rollover, queued levels, three eligible offers and maximum ranks | `progression.gd`, `abilities.gd`, all six upgrades: Arcane Bolt, Chain Lightning, Flame Aura, Frost Touch, Swift Steps, Iron Guard |
| M4 | 180 active seconds, wave boundaries, weighted three-enemy mix, difficulty, Boss introduction, warnings, both phases, victory, defeat and clean retry | `waves.gd`, `enemy_ai.gd`, `survival.gd`, `boss_attacks.gd`, `persistent_progression.gd` |
| M5 | One settlement, Star Essence, three permanent bonuses, buys, Normal/Hard, stage records, settings, backup and recovery | `progression_service.gd`, `persistent_progression.gd`, `save_store.gd`, M5 fixture, native update evidence |
| M6 | Hero and enemy presentation, skill cues, Boss feedback, audio mixer/music/SFX, portrait layout, reduced effects and dense combat | `presentation.gd`, `audio_feedback.gd`, `mobile_ux.gd`, rendered frames and performance probe |
| M7 | Android APK verification, startup, touch, airplane mode, local storage and lifecycle; iOS project/export readiness | Native Android logs and [iOS beta](M8_IOS_BETA.md). Physical mobile tests and signed iOS checks remain open. |

## Save compatibility

- The added M5 schema-1 fixture includes 90 Star Essence, all three ranks, Normal and Hard records, and both volume levels, and lacks the later optional Reduced Effects field. The test loads it, confirms the Hard unlock and default effects setting, writes one setting, reopens it, and compares the complete supported profile and settlement fields.
- Existing store and progression tests cover corrupt or missing data, valid backup recovery, write errors and retry, invalid inputs, future schemas, duplicate settlements and double purchases.
- The native update uses the unchanged app ID, the same signer, build 1 to build 2, and `adb install -r`. The initial update retained the isolated committed profile byte for byte. Native post-update play and restart evidence is in the [test report](M8_TEST_REPORT.md).
