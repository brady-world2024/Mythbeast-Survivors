# M11 Baseline Audit

The Crystal Caverns branch starts at `72df00e`, the M10 merge on GitHub main. The original checkout was clean and its tracked tree matched the merge.

| Area | Observed M10 behavior |
| --- | --- |
| Stage runtime | Whispering Grove owns the common arena, RunTimeline, Player, WaveSpawner, upgrades, chest choice and settlement. LevelDefinition already carries waves, elite encounters and the Boss scene. The arena currently casts the environment to the Grove presentation class. |
| Stage catalog | Crystal Caverns has a reserved stage ID and preview. Its catalog entry is disabled. Hard uses a global Grove Normal prerequisite. |
| Spawning | WaveSpawner has weighted entries, live caps, difficulty modifiers and collision-aware placement. Boss introduction dismisses wave actors and clears pending player effects. |
| Battle | The Grove Beast uses ordinary health, hit, slow and reward connections. M9 abilities and M10 characters use shared targeting and damage paths. |
| Persistence | Schema 2 preserves v1 progress, validates both reserved stage IDs and owns global and character records. No schema bump is needed to activate the existing Caverns ID. |
| Mobile | Compatibility renderer, native Android/iOS presets and portrait touch remain in place. The M10 Android emulator evidence covers unlocks and early movement, while physical-device and Apple Silicon iOS runtime checks remain open. |

Implementation shares the existing arena scene and expands its environment, encounter and hazard data. Stage data owns its prerequisites. The same settlement applies rewards and records for either world.

Godot 4.7.2 Standard ran from fresh archives. Both smoke wrappers imported resources and checked main-scene startup before their suites. The GUI fixture also captured the original Grove, pause and menu screens in a 432 × 960 desktop window.

| Command | Checks | Failures |
| --- | ---: | ---: |
| `bash scripts/test-godot.sh` | 899 | 0 |
| `bash scripts/test-godot.sh --gate` | 577 | 0 |
| `godot --path <archive> --resolution 432x960 --fixed-fps 60 --script res://tests/smoke/foundation.gd -- <capture-directory>` | 52 | 0 |

All three runs exited zero. The wrappers used an isolated save directory. Logs are in `build/m11/logs/` and captures in `build/m11/baseline-screens/`.
