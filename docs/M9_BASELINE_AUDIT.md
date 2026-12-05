# M9 Baseline Audit

M9 starts at `861391d` on a clean working tree. The baseline includes M8's closed-beta preparation and the responsive Whispering Grove bounds fix. The actual project guide is `README`. The companion project kit provides the gameplay, QA, English-content, and native-export guidance. M9 is a gameplay milestone for the existing offline native game.

| System | Baseline and M9 integration point |
| --- | --- |
| Skills | `AbilityDefinition` resources define the six base skills. `RunAbilities` owns ranks, seeded offers, derived stats, Chain Lightning, Flame Aura, and Frost Touch. Arcane Bolt has separate auto-target selection and a bounded projectile lifecycle. M9 extends the same rank and selection authority. |
| Combat | Normal foes and the active boss share the `combat_enemies` target group and Health contract. Existing damage, slow, healing and invulnerability can be reused. The dormant boss is excluded until its existing intro completes. |
| Level | `RunTimeline` owns active-play time. Three configured waves run for 180 seconds. The arena uses the same pause state for the world, XP choices and the result screen. M9 can schedule elites against the active clock and route treasure through the same modal owner. |
| Progression | `ProgressionService.settle` authorizes and saves one run result. A failed save freezes the outcome for retry. Save schema 1 stores progression, records and settings. M9 ownership and temporary modifiers belong to the arena runtime. Chest essence can join the existing settlement transaction without a schema change. |
| Mobile | Responsive viewport walls and safe-area-aware UI are in the baseline. Historical Android simulator and iOS limitations remain recorded in the [M8 device matrix](M8_DEVICE_MATRIX.md). |

Validated before gameplay changes on Godot 4.7.2 Standard in a fresh isolated project copy:

| Command | Result |
| --- | --- |
| `bash scripts/test-godot.sh` | 15 suites, 446 checks, 0 failures |
| `bash scripts/test-godot.sh --gate` | 8 suites, 138 checks, 0 failures |

Raw output is in `build/m9/logs/baseline-full.log` and `build/m9/logs/baseline-gate.log`. The scripts import and boot before running smoke suites and isolate save writes.
