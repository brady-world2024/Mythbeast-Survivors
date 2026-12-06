# M10 Test Report

M10 started at `27f9f49`, the M9 merge on GitHub main. Verification used Godot 4.7.2 Standard. Wrapper runs imported a clean source copy, launched the configured main scene and used isolated test profiles. [Baseline audit](M10_BASELINE_AUDIT.md)

## Automation

| Profile | Suites | Checks | Failures |
| --- | --- | --- | --- |
| M9 baseline complete regression | 20 | 621 | 0 |
| M9 baseline critical gate | 13 | 300 | 0 |
| M10 final complete regression | 29 | 899 | 0 |
| M10 final critical gate | 22 | 577 | 0 |

New suites cover 24 roster and starting build checks, 36 talent checks, 33 visual contract checks, 22 selection and touch checks, 28 unlock checks, 28 migration checks, 35 navigation and restart checks, 23 record checks, and 46 battle and balance checks. The selection suite uses actual mouse and touch events in four viewports and a simulated safe area. The old smoke suites run through the new selection route and still cover movement, menus, pause, audio, skills, elites, treasure, difficulty and settlement.

Independent review reproduced a six-slot Bram or Lumi build that could acquire Bolt modifiers without the attack that triggers them. The new prerequisite is data-authored, available on the same terms to every hero, and shared by starters, level-ups and Ability Boost. It keeps the two evolution recipes and their existing behavior. The check failed twice before the fix and passed afterward. The first-rank Arcane Bolt card now describes the actual attack it grants.

```sh
bash scripts/test-godot.sh
bash scripts/test-godot.sh --gate
for script in scripts/build-android-debug.sh scripts/export-ios.sh scripts/test-godot.sh; do
  bash -n "$script"
done
```

Full and gate results are recorded in `build/m10/logs/final-full.log` and `build/m10/logs/final-gate.log`. Direct sandboxed runs sometimes emit a macOS CA-access diagnostic. The final wrapper runs finished without script or resource errors.

## Rendered playthrough and mobile layout

The [playthrough fixture](../tests/support/m10_playthrough.gd) uses the actual application screens and isolated profiles. It selects Aster, purchases and selects Bram and Lumi, fights with their real starting builds and observes their talents. Aster's elite combat reward flows through the treasure picker and displays a ten-point cache bonus at Victory. Every hero reaches the 180-second guardian phase, applies actual damage, settles a victory against the staged guardian, and restarts with clean temporary state. Bram uses Inferno Barrier and Lumi's upgraded Healing Sprite keeps the existing companion. The fixture stages enemy positioning, the survival clock and Boss HP to make these checks repeatable.

The two successful Mac captures were 540 × 960 and 390 × 844. Each run passed 88 checks and saved 14 images. The reviewed captures show portraits and states, the spell, guard and companion feedback, and the Boss result layout. Final screenshots are under `build/m10/screens/final-540x960/` and `build/m10/screens/final-390x844/`. The 360 × 800 and 414 × 896 sizes were additionally covered by the headless touch and layout checks. Longer details use the scroll area while Back and Continue stay fixed.

```sh
mkdir -p build/m10/screens/reproduction
"${GODOT_BIN:-godot}" --path . --resolution 390x844 --fixed-fps 60 \
  --script res://tests/support/m10_playthrough.gd -- "$PWD/build/m10/screens/reproduction"
```

The full, unassisted three-minute difficulty curve remains a manual balance check. [Controlled Normal and Hard balance cases](CHARACTER_BALANCE.md)

## Rendered performance

The [probe](../tests/support/performance_probe.gd) sampled 180 rendered frames per scenario on Apple M4 in Compatibility mode at 432 × 960, with the app limited to 60 FPS and VSync disabled. Each hero's talent was active in at least one sampled frame. The 20-enemy cases held the actor count throughout. Each Boss sample remained in Phase 2. Godot's static allocator monitor excludes GPU memory and whole-process memory.

| Scenario | Hero | FPS | P95 frame time | Peak nodes | Peak projectiles | Static MiB |
| --- | --- | --- | --- | --- | --- | --- |
| 20 enemies | Aster | 60.42 | 18.07 ms | 329 | 2 | 39.71 |
| 20 enemies | Bram | 60.38 | 17.74 ms | 326 | 0 | 39.80 |
| 20 enemies | Lumi | 60.43 | 17.72 ms | 338 | 5 | 39.71 |
| Boss Phase 2 | Aster | 60.46 | 17.48 ms | 214 | 2 | 39.05 |
| Boss Phase 2 | Bram | 60.43 | 17.75 ms | 211 | 0 | 39.07 |
| Boss Phase 2 | Lumi | 60.45 | 17.57 ms | 223 | 5 | 39.13 |

The switching fixture performed six starts or replays per layout. Fresh-run nodes ranged from 219 to 221 and the preceding arena was freed. These short scenarios characterize desktop rendering. Sustained thermal load and physical-phone frame pacing need device samples.

```sh
"${GODOT_BIN:-godot}" --path . --resolution 432x960 --disable-vsync --max-fps 60 \
  --script res://tests/support/performance_probe.gd -- 20 hero=bram signature
```

Run with `hero=aster`, `hero=bram`, or `hero=lumi`. Use `0` instead of `20` for the Boss. Logs are in `build/m10/logs/profile-20-*` and `profile-0-*`.

## Native validation

The final Android debug APK installed on a disposable Android 16 / API 36 arm64-v8a emulator with airplane mode enabled, Wi-Fi and mobile data disabled. The fresh profile opened Aster by default, showed both paid heroes locked, rejected an unaffordable purchase, and prevented an unowned hero from advancing. A byte-verified v1 fixture then seeded 250 Star Essence. Touch purchases changed the balance to 175 after Bram and 75 after Lumi. Cold launches restored each selection, and the saved profile retained the original ranks, global records, audio values and settlement ID.

Bram entered the Grove and moved from the center to the right edge at 1080 × 1920. Lumi did so at 1080 × 2400. The screenshots show their different starting combat effects and the permanent health upgrade applied once. Reaching the extreme edge can crop part of the hero sprite while the foot collider stays in bounds. The emulator run covered selection, migration, purchase, startup and early combat. Its log contained no script parse or Java fatal errors. The emulator reported 184,733 KiB PSS for Bram and 188,108 KiB for Lumi just after the movement fixture. Emulator FPS and physical-device performance remain unmeasured.

The first two harness attempts exposed test-side validation issues. One looked for the new fields in the legacy profile section, and one anchored the character class text against an OCR artifact. The corrected harness completed successfully with the same final APK used for the second attempt.

```sh
bash scripts/build-android-debug.sh build/m10/native/final/MythbeastSurvivors-m10-debug.apk
adb -P 5547 -s emulator-5574 install build/m10/native/final/MythbeastSurvivors-m10-debug.apk
adb -P 5547 -s emulator-5574 shell wm size 1080x2400
adb -P 5547 -s emulator-5574 shell am start -W -n io.github.bradyworld2024.mythbeastsurvivors/com.godot.game.GodotAppLauncher
adb -P 5547 -s emulator-5574 shell input swipe 540 1368 930 1368 2700
```

The commands assume a dedicated ARM64 AVD and separate ADB port. The local evidence, screen captures, hash and export log are under `build/m10/native/final/`. The existing AAPT2 themed-icon reference warning appeared during export. Signature, alignment, manifest and installation checks succeeded.

The iOS preset produced a resource pack. Loading that pack on the Mac instantiated all three character talents in the real arena and confirmed the test fixture was excluded. Both installed iOS simulator libraries contain x86_64 only. Apple Silicon simulator gameplay remains blocked by the missing arm64 slice, and iPhone installation needs a signed build and a physical device.

## Manual acceptance

Play one full Normal and Hard run with each hero, then close and relaunch to confirm unlocks, selection and records. On physical Android and iPhone devices, confirm touch dragging, long roster descriptions, cutout and gesture insets, cast feedback and sustained frame pacing. Test update over an isolated representative v1 profile and review the remembered hero, remaining balance, permanent ranks and global records.
