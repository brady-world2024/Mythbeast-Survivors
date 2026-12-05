# M9 Test Report

Godot 4.7.2 Standard was run on macOS. Headless verification imported an isolated copy and launched the configured main scene for both profiles. Rendered gameplay used Apple M4 and OpenGL Compatibility. Test profiles were isolated from the player's local save.

## Automated results

| Profile | Suites | Checks | Failures |
| --- | --- | --- | --- |
| M8 boundary, complete regression | 15 | 446 | 0 |
| M8 boundary, critical gate | 8 | 138 | 0 |
| M9, complete regression | 20 | 621 | 0 |
| M9, critical gate | 13 | 300 | 0 |

New coverage includes 59 checks for the four skills and six-slot rules, 22 for recipes and effects, 20 for elite variants and placement, 22 for treasure and modal coordination, and 39 for combat matchups. The combat matrix exercises five timed weapon paths against three regular enemies, two elite variants, and the active guardian. It also checks Chain Lightning, Frost Touch, Swift Steps, Iron Guard, Healing Sprite, and both evolutions against the guardian or player as applicable.

Existing suites cover Normal and Hard, movement on multiple viewport sizes, Boss attacks, XP, previous abilities, pause, retry, victory, defeat, audio, and local progression. The profile regression confirms saved values can be loaded, failed writes never publish rewards, a retry must retain the originally approved cache, and the currency cap is enforced. The save schema remains version 1. The mobile layout suite tests both evolution card descriptions and recipes at two logical widths and after resizing.

| Reproduced defect | Final behavior |
| --- | --- |
| XP paused the tree before an overlapping chest's physics callback. | Both pickups register in that step. Level-up shows first and the clock stays paused across the modal handoff. |
| A chest could appear behind the HUD or outside the top of the view. | Visible drop bounds clear the HUD, including the north edge and a resize from 540 × 1200 to 540 × 960. The added fixture had four failures before the change and zero afterward. |
| Wrapped evolution text extended outside its selection card. | The card grows vertically with its labels. The added layout fixture had six failures before the change and zero afterward. |
| Elite appearance used the Boss entrance cue and switched the survival soundtrack. | Elite appearance requests an existing SFX cue without triggering a music transition. The rendered playthrough checks the active survival track. |
| A Cache could be offered when the profile balance was full. | The Cache respects capacity, shows the actual amount that fits, and is excluded at the cap. Missing custom reward rules use default data. |

Run the checks from the project root with Godot 4.7.2 available as `godot` or through `GODOT_BIN`.

```sh
bash scripts/test-godot.sh
bash scripts/test-godot.sh --gate
bash -n scripts/build-android-debug.sh scripts/export-ios.sh scripts/test-godot.sh
```

Local logs are at `build/m9/logs/full.log` and `build/m9/logs/gate.log`. Sandbox-only invocations can emit a macOS system CA diagnostic. The official wrappers above were checked on a clean import outside that sandbox and include no such diagnostic.

## Rendered run

[The playthrough fixture](../tests/support/m9_playthrough.gd) drives real menus, movement, Arcane Bolt, XP pickup, skill choices, both elite drops, the exclusive treasure modal, cache and surge choices, evolution selection, and the guardian fight. It captures the results and restarts three times to verify that a new arena clears skill, evolution, and temporary damage state. Test access stages the timeline, enemy health, positioning, and upgrade prerequisites for reproducibility. Real combat and choice handling are exercised after each setup. Export presets exclude test scripts.

```sh
mkdir -p build/m9/screens/reproduction
"${GODOT_BIN:-godot}" --path . --resolution 432x960 --fixed-fps 60 \
  --script res://tests/support/m9_playthrough.gd -- "$PWD/build/m9/screens/reproduction"
```

The rendered verification uses 540 × 960 and 432 × 960 windows. The two sizes approximate 9:16 and 9:20 physical display ratios. Log outputs and captured frames are kept under `build/m9/`.

Both portrait runs passed 113 checks with zero failures at 540 × 960 and 432 × 960. The inspected screenshots show each elite, the four new skills, the Frozen Storm card, Inferno Barrier's aura and retaliation, the treasure panel, the guardian's Phase 2 warning, and the 10 Essence treasure line on Victory. The additional ability snapshots stage their own local battle. The game UI itself stays in English. The screenshot sets are `build/m9/screens/final-9x16/` and `build/m9/screens/final-9x20/`.

## Rendered pressure cases

[The load probe](../tests/support/performance_probe.gd) measures 180 rendered frames per scenario at a 60 FPS app limit with VSync disabled. Active enemies were stable across all sampled frames. The guardian was verified in the requested phase at the start and end of each sample. Static memory is Godot's allocator monitor in MiB. It excludes GPU allocation and total system process memory.

| Case | Configuration | FPS | p95 frame ms | Peak nodes | Peak projectiles | Static MiB |
| --- | --- | --- | --- | --- | --- | --- |
| A | 10 enemies, base Arcane Bolt | 60.44 | 17.48 | 266 | 1 | 38.87 |
| B | 20 mixed enemies, original abilities | 60.46 | 17.82 | 342 | 9 | 39.49 |
| C | 20 enemies including Emerald Slime with projectile bursts | 60.45 | 18.05 | 342 | 9 | 39.88 |
| D | 20 enemies, Spirit Blades, Meteor Bloom, Thorn Volley, Chain Lightning and Frozen Storm | 60.42 | 18.18 | 351 | 12 | 39.58 |
| E1 | Guardian Phase 1 with high-rank skills and both evolutions | 60.40 | 17.73 | 212 | 1 | 38.71 |
| E2 | Guardian Phase 2 with the same build | 60.43 | 17.54 | 212 | 1 | 38.72 |

Case F repeats the desktop playthrough to compare fresh-run node counts after repeated evolutions, elite deaths, and chest picks. The 540 × 960 run recorded [220, 218, 218] and the 432 × 960 run recorded [218, 218, 218]. Small differences reflect normal spawn timing. The fixture checks that the old arena is freed after each restart. These short Mac measurements indicate render-load behavior under controlled scenarios. Sustained thermal behavior, mobile frame pacing, and comparative hardware measurements need physical-device runs.

```sh
"${GODOT_BIN:-godot}" --path . --resolution 432x960 --disable-vsync --max-fps 60 \
  --script res://tests/support/performance_probe.gd -- 20 advanced
```

The other fixture argument lists are `10 basic`, `20`, `20 elite`, `0 advanced phase1`, and `0 advanced`. Logs are `build/m9/logs/performance-A.log` through `performance-E2.log`.

## Native Android and iOS

The final Android debug artifact is `build/m9/native/final/MythbeastSurvivors-m9-debug.apk`. The export script validated its debug signing, alignment, application identity, minimum API 24, target API 36, arm64-v8a package, and manifest permissions. The SHA-256 is recorded alongside the APK. AAPT2 repeated the launcher template's themed-icon reference warning. The APK still installed and launched.

An isolated Android 16 / API 36 ARM64 emulator ran the final APK with airplane mode on and Wi-Fi and mobile data disabled. The 1080 × 1920 and 1080 × 2400 runs reached the meadow edge using touch drags. At 1080 × 2400, the hero collected XP, selected Spirit Blades and Meteor Bloom through the native upgrade cards, and encountered Emerald Slime. The 00:48 capture shows the elite and Spirit Blades in combat. The run ended in a valid Defeat at 00:53 with 28 kills and 5 Star Essence. This native run did not reach an elite chest, Royal Fangling, or the guardian. The captures and OCR timeline are in `build/m9/native/final/1080x2400/live/` and `build/m9/native/final/live-timeline.txt`. Android logcat reported no Godot script or Java fatal error.

```sh
bash scripts/build-android-debug.sh build/m9/native/final/MythbeastSurvivors-m9-debug.apk
adb -s emulator-5572 install build/m9/native/final/MythbeastSurvivors-m9-debug.apk
adb -s emulator-5572 shell wm size 1080x2400
adb -s emulator-5572 shell am start -W -n io.github.bradyworld2024.mythbeastsurvivors/com.godot.game.GodotAppLauncher
adb -s emulator-5572 shell input swipe 540 1368 930 1368 2700
```

These commands assume a dedicated emulator. The evidence run assigned it a separate ADB server on port 5546 and also repeated the swipe at 1080 × 1920. `dumpsys meminfo` recorded 175,829 KiB PSS at the result screen. SurfaceFlinger's game layer exposed no valid presentation timestamps, so a mobile FPS result is unavailable. The six render-load scenarios above were measured on the Mac.

Xcode detects the installed iOS 26 simulator devices. The installed Godot debug and release simulator archives both report x86_64 only via `xcrun lipo -archs`; they lack the arm64 simulator library for a native Apple Silicon run. An iPhone build also requires the signing setup described in the iOS guide. M9 iOS playback and physical-device checks remain open.

## Manual acceptance still needed

Play full unassisted Normal and Hard runs with touch controls. Observe each new skill at multiple ranks plus the six-slot cap. Build both evolution recipes, distinguish both elites and their warnings, collect both chests, and verify the reward UI, boss transition, outcome settlement, and fresh restart. Update over a representative prior save and check permanent purchases, settings, and records. Repeat on physical Android and iPhone devices, including short and tall screens, cutouts, and gesture insets. Inspect warning contrast during overlapping effects and listen to the reused cue mix on device.
