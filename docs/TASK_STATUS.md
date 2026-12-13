# Mythbeast Survivors Task Status

M8 candidate 0.2.0-beta.1 uses product version 0.2.0 and native build 2. Android is conditionally ready for controlled testing. iOS development and TestFlight artifacts await Apple Team and signing prerequisites.

| Check | Command or evidence | Result |
| --- | --- | --- |
| Fresh import, launch and critical gate | `bash scripts/test-godot.sh --gate` on a clean project copy | 8 suites, 125 checks, 0 failures |
| Complete headless regression | `bash scripts/test-godot.sh` on the same copy | 15 suites, 427 checks, 0 failures |
| Release tool syntax | `bash -n` on `build-android-debug.sh`, `export-ios.sh`, `test-godot.sh` | Exit 0 |
| Android final candidate | `bash scripts/build-android-debug.sh <candidate>`, AAPT2, apksigner, zipalign, unzip and SHA-256 | Exit 0, build 2, signed debug, complete runtime and notices |
| Android update | `adb install -r <candidate>` on isolated API 36 device after M7 install | Stable signer and ID, installed and launched, prior save byte-identical |
| Offline game and restart | Android update probe plus final artifact startup check | Offline combat, save settlement and permanent purchase on the probe. Candidate cold startup, stage selection, early combat and save compatibility verified separately |
| iOS prerequisites | `xcodebuild -checkFirstLaunchStatus`, `xcrun devicectl list devices`, `env -u GODOT_IOS_TEAM_ID bash scripts/export-ios.sh` | Xcode configured, zero devices and zero valid signing identities reported. Wrapper rejected the missing Team ID and produced no Xcode game |
| Store materials | English master copy, seven previews, privacy draft and content questionnaire evidence | Prepared locally. Four Android captures and three desktop review references |

Read the [test report](M8_TEST_REPORT.md), [bug tracker](M8_BUG_TRACKER.md), and [candidate report](M8_RELEASE_CANDIDATE_REPORT.md) for limitations and next approval gates. Continue with physical-device coverage and an approved feedback channel before rollout. Source review, local package generation and testing involved no upload, invitation, purchase or submission.

## Responsive meadow follow-up (2026-12-04)

Whispering Grove drew the meadow beyond four fixed collision walls. The viewport expands with the window aspect ratio, so tall and wide screens showed additional grass outside those walls. The live collision and spawn bounds now follow the centered logical viewport. The texture scales only when needed to cover the view. If the viewport shrinks, existing actors and XP stay inside the new bounds. The HUD remains a screen overlay and can cover the hero near the top edge.

- Reproduced 16 failures with the new movement assertions against the fixed-wall layout.
- Passed 50 movement assertions, including all four edges at 9:16, 9:20 and 4:5, continuous wall sliding, resize handling, XP retention, camera shake and extra-tall texture coverage.
- `bash scripts/test-godot.sh` passed 446 checks. `bash scripts/test-godot.sh --gate` passed 138 checks.
- The verified local APK is `build/grove-qa/MythbeastSurvivors-responsive-meadow-debug.apk`. Build logs and `SHA256SUMS` are beside it.
- Installed the old and fixed APKs on an isolated Android 16 emulator. The same east, south and north swipes crossed the old collision lines at 1080 × 1920 and 1080 × 2400. At 1080 × 2400 the cape center after the south swipe was around y=1820 in the old build and y=2195 in the fixed build. Verified the edge reached in the screenshots under `build/grove-qa/native/`. Clipping and HUD overlap remain possible at the extreme screen edges.

## M9 Advanced Combat

The Grove now has ten base abilities with six equip slots, two separately chosen evolutions, two scheduled elites, and treasure rewards. The M5 save format remains version 1. The [M9 test report](M9_TEST_REPORT.md) records run commands, rendered evidence, and outstanding device checks. The [project architecture](ARCHITECTURE.md) links the system guides.

The full Godot suite passed 621 checks and the gate passed 300. Two rendered portrait playthroughs passed 113 each. The final local debug APK ran offline on Android 16, with touch movement observed at both tested aspect ratios and Emerald Slime reached during a natural run. Native chest, second elite, and Boss coverage, physical Android and iPhone validation, and mobile frame timing remain open. No release artifact was distributed.

## M10 Playable Characters

Aster, Bram, and Lumi use the same Player and offer different starters, stats and focused talents. Character Selection sits between Play and the existing stage and difficulty selection. Unlocks, last selection and per-character records are local schema 2 data. Existing v1 progression is retained.

Read the [M10 baseline audit](M10_BASELINE_AUDIT.md), the [character guide](CHARACTER_SYSTEM.md), and the [M10 test report](M10_TEST_REPORT.md) for commands, evidence, and device coverage.

## M11 Crystal Caverns

World 2 has its own environment, three enemy families, two elite encounters, Resonance Crystals, and the two-phase Prismheart Guardian. Stage and Hard unlocks derive from the existing save records. The game keeps the shared hero, combat, reward, and run systems for both worlds.

[Stage details](CRYSTAL_CAVERNS.md) · [M11 tests and native evidence](M11_TEST_REPORT.md) · [M11 performance](M11_PERFORMANCE_REPORT.md) · [World expansion guide](WORLD_EXPANSION_GUIDE.md)

M11 passed 1256 complete checks and 930 gate checks. Its Android 16 emulator evidence covers both tested aspect ratios. See the M11 report for physical-device and iOS limits.

## M12 Random Events and Exploration

The two existing stages now offer seeded shrine, altar, cache and spirit discoveries. Event choices reuse the shared picker and reward ledger. The 25-second elite trial shares the regular enemy and elite caps. The player casts, movement, XP and companion paths retain their existing rules with bounded run-only effects.

[Baseline](M12_BASELINE_AUDIT.md) · [Event system](RANDOM_EVENT_SYSTEM.md) · [Interactions](EXPLORATION_INTERACTIONS.md) · [Executed checks](M12_TEST_REPORT.md) · [Performance](M12_PERFORMANCE_REPORT.md)

## M13 Silhouette Combat and Game Feel

The current sprite art determines character body and weapon contact. Both worlds use shared damage resolution, readable HP and combat indicators, and configurable native vibration. The desktop gate, complete regression, paired performance comparison, and rendered combat fixtures passed. The debug APK ran offline on an Android emulator at both tested portrait sizes. The iOS resource pack mounted in a standalone Godot process. Physical phone feel, vibration, and sustained frame timing remain open.

[Baseline](M13_BASELINE_AUDIT.md) · [Collision architecture](COLLISION_ARCHITECTURE.md) · [Feedback](M13_COMBAT_FEEDBACK.md) · [Test report](M13_TEST_REPORT.md) · [Performance](M13_PERFORMANCE_REPORT.md)
