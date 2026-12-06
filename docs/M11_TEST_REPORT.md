# M11 Test Report

The branch started at the M10 merge, `72df00e`. A clean-copy import and main-scene startup preceded each regression. Godot 4.7.2 Standard used disposable profiles throughout. [Baseline audit](M11_BASELINE_AUDIT.md)

| Profile | Suites | Checks | Failures |
| --- | ---: | ---: | ---: |
| M10 baseline full | 29 | 899 | 0 |
| M10 baseline gate | 22 | 577 | 0 |
| M11 full | 34 | 1256 | 0 |
| M11 critical gate | 27 | 930 | 0 |
| M11 guided playthrough, headless | 1 | 127 | 0 |
| M11 guided playthrough, desktop renderer | 1 | 156 | 0 |

New coverage includes stage resources, unlocks, shared difficulty modifiers and persistent attribution, real enemy movement and hostile shots, crystal warning geometry and pause, the two-phase guardian, and 251 character and ability matchups. Existing Grove, M9, and M10 suites still run. The save store test reproduces the fractional-time failure in the old staged verifier. The new verifier checks the bytes and accepts their validated JSON representation. The test commits the fractional record, reloads it, and preserves it in a backup.

```sh
bash scripts/test-godot.sh
bash scripts/test-godot.sh --gate
"${GODOT_BIN:-godot}" --headless --path . --fixed-fps 60 \
  --script res://tests/support/m11_playthrough.gd
"${GODOT_BIN:-godot}" --path . --resolution 432x768 --fixed-fps 60 \
  --script res://tests/support/m11_playthrough.gd -- "$PWD/build/m11/desktop"
```

The logs are in `build/m11/logs/final-full.log`, `build/m11/logs/final-gate.log`, and `build/m11/playthrough.log`. The test fixtures remain outside mobile exports.

## Rendered journey

The [playthrough](../tests/support/m11_playthrough.gd) used the real menu, hero selection, stage selection, pause, two reward pickers, victory, defeat and restart. It staged the Grove prerequisite, confirmed the Caverns lock opened, and then covered XP, all three waves, both elite chest drops, a shard dodge, a hazard dodge, and the three guardian attack dodges. Hero auto-attacks dealt the final blow to the Caverns guardian. A Hard-mode crystal pulse dealt a fatal hit to Aster, saved the defeat, and the result button restarted with the same hero, stage, and difficulty. Reloading the application scene reads the same on-disk profile and retains the Caverns clear and Hard access.

The runner uses scheduled clock advances, controlled spawn waits, actor positions and HP staging. It logs each aid. The 26 actual desktop images cover the primary 432 × 768 window, Bram at 372 × 806, and Lumi at 520 × 716. Screenshots, including the guardian health bar, warnings, treasure, and the victory and defeat panels, are in `build/m11/desktop/`.

## Controlled balance

The [matchup fixture](../tests/smoke/caverns_matchups.gd) applies the ten base abilities and two evolutions across cavern enemy types and the guardian as applicable. Three selected builds using ordinary steering, actual timed combat and 11–13 rank gains defeated the guardian on both difficulties. The measured times cover the Boss fight portion in controlled conditions.

| Hero | Normal | Hard |
| --- | ---: | ---: |
| Aster | 14.45 s | 18.68 s |
| Bram | 23.45 s | 28.70 s |
| Lumi | 18.40 s | 23.40 s |

The normal timer boundaries, three enemy caps, safe spawn geometry, protective introduction, hit limits, and independent Hard data have automated coverage. Unassisted three-minute difficulty across complete runs, sustained phone load, and touch feel on physical Android and iPhone remain manual checks. [Desktop performance evidence](M11_PERFORMANCE_REPORT.md)

## Native exports

The final native build uses Godot 4.7.2, the existing application identity, and local debug signing. Android export verified signature schemes v2 and v3, alignment, the arm64-v8a ABI, min SDK 24, target SDK 36, manifest permissions, and the presence of the Caverns resources. The existing AAPT2 themed-icon reference warning appeared. The APK has the stage content and excludes test, script and document folders.

The exact APK installed on an isolated Android 16 / API 36 arm64-v8a emulator in airplane mode with Wi-Fi and mobile data disabled. A fresh profile showed the Grove prerequisite. Restoring the version 1 fixture exposed Caverns Normal while keeping Caverns Hard locked. Both 1080 × 1920 and 1080 × 2400 entered Wave 1, moved Aster from the center to the right boundary with touch input, and paused and resumed. Screenshots taken two seconds apart while paused were identical. The legacy save retained its bytes, and the existing vitality rank appeared as 110 maximum HP. The harness exited zero and its log had no Java fatal or GDScript error. The extreme edge crops part of the hero sprite while its foot collider stays in bounds.

Android reported 174,742 KiB PSS after the first viewport case and 192,749 KiB PSS after the taller case. These are short emulator process readings. The emulator run covers startup, access, touch and early combat. The longer Boss, treasure and settlement exercises use the separate desktop fixture.

The iOS preset produced a resource pack. An isolated macOS Godot process loaded it as its sole pack and passed 18 checks, including the actual Caverns and Prismheart scenes, final fractional-time saves, and exclusion of the test directory. `lipo` reported device libraries with `arm64` and simulator libraries with `x86_64` only. Apple Silicon iOS Simulator gameplay is blocked by the missing simulator engine slice. Physical iPhone testing requires a signed app and a phone.

```sh
bash scripts/build-android-debug.sh build/m11/native/final/MythbeastSurvivors-M11-debug.apk
adb -P 5547 -s emulator-5574 install build/m11/native/final/MythbeastSurvivors-M11-debug.apk
adb -P 5547 -s emulator-5574 shell wm size 1080x2400
adb -P 5547 -s emulator-5574 shell input swipe 520 1392 900 1392 2400
"${GODOT_BIN:-godot}" --headless --path . \
  --export-pack iOS build/m11/native/final/MythbeastSurvivors-M11-iOS-resources.pck
```

The ADB commands assume a dedicated ARM64 emulator and isolated ADB server. Exports and checksums are in `build/m11/native/final/`. Android screenshots and logs are in `build/m11/native/final/arm64-api36/`. The pack test and template architecture evidence are in `build/m11/native/ios-check-final-pack.log` and `build/m11/native/ios-check-architectures.log`.
