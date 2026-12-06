# M12 Test Report

M12 started at the M11 merge, `9e23bd1`. Godot 4.7.2 Standard imported and launched the project before both regressions. Tests used separate save files. [Baseline audit](M12_BASELINE_AUDIT.md)

| Profile | Suites | Checks | Failures |
| --- | ---: | ---: | ---: |
| M11 baseline full | 34 | 1256 | 0 |
| M11 baseline gate | 27 | 930 | 0 |
| M12 full | 38 | 1346 | 0 |
| M12 critical gate | 31 | 1020 | 0 |
| M12 guided playthrough, headless | 1 | 127 | 0 |
| M12 guided playthrough, rendered 432 × 768 | 1 | 151 | 0 |
| M12 guided playthrough, rendered 372 × 806 | 1 | 151 | 0 |

The four dedicated suites cover weighted seeded schedules, distinct placements, real physics obstacles and hazards, viewport clearance, proximity, pause and expiry, reservation replay, all three blessings and hero stats, attraction around actual gems, and trial success, timeout, cleanup, difficulty and wave caps. The dedicated scopes passed 8 schedule, 29 placement/lifecycle, 26 effect and 27 trial checks. The full matrix retains both M11 guardians, all M9 abilities and rewards, M10 character flows and save compatibility. The legacy mobile and progression suites still run.

An independent reproduction found a Caverns resize that moved a Resonance Crystal disk onto a marker that remained on-screen. An isolated physics regression failed before the fix and passed after the director began using the hazard field's rebuild signal to check the new damage radius. Another independent Godot Hard-run probe passed 14 checks for modal ordering, separate upgrade and event rolls, duplicate prevention and serialized rewards.

```sh
bash scripts/test-godot.sh
bash scripts/test-godot.sh --gate
"${GODOT_BIN:-godot}" --headless --path . --fixed-fps 60 \
  --script res://tests/support/m12_playthrough.gd
"${GODOT_BIN:-godot}" --path . --resolution 432x768 --fixed-fps 60 \
  --script res://tests/support/m12_playthrough.gd -- "$PWD/build/m12/desktop-432x768"
```

The final raw suite logs are `build/m12/logs/final-full.log` and `build/m12/logs/final-gate.log`. The runner is [m12_playthrough.gd](../tests/support/m12_playthrough.gd). It logs each staging aid. The desktop runs saved 23 images each in `build/m12/desktop-432x768/` and `build/m12/desktop-372x806/`.

## Guided runs

- Aster in Whispering Grove uses the real Interact prompt, retains a queued shrine interaction behind a same-frame level-up, chooses Swift Winds, activates a cache by synthetic touch and receives a pending Essence bonus. The touch leaves the virtual stick unclaimed and the hero stationary. Grove victory settles one shared reward ledger.
- Lumi in Crystal Caverns discovers an altar, leaves, returns, accepts and finishes a real Prismatic Mite with normal automatic attacks after the fixture brings it to one HP. Success opens one treasure selection and produces no normal elite chest. The second event visibly follows Lumi and draws in a real gem outside its normal radius, with Healing Sprite active.
- Bram pauses an active Caverns trial, resumes and runs its entire 25 seconds. The test keeps the opponent alive outside attack range so the timer can expire. Timeout awards nothing. Ignoring the next cache does not delay the Boss. A staged lethal hit triggers Defeat.
- The fixture advances the survival clock to the authored seed windows and uses ordinary movement and pickers. Both guardians enter through the normal transition. The Prismheart warning was observed, and finishing damage was staged to verify terminal settlement and restart. Reopening the disk profile preserves both stage results, the saved hero and the balance. Temporary effects and event state reset on replay.

## Android and iOS

The isolated Android 16 / API 36 ARM64 emulator ran offline. A fresh profile showed Caverns locked, and loading the v1 fixture opened it without a write. Whispering Grove at 1080 × 1920 and Crystal Caverns at 1080 × 2400 both moved by touch and paused and resumed. Two screenshots taken two seconds apart while paused were pixel-identical. The test then used an unaccelerated Caverns run. At active 00:36 a discovery notification appeared. At 00:42 the hero reached the Risk Altar prompt. A real tap opened both choice cards at 00:43. The harness exited zero and its logs contained no runtime script or Java fatal errors.

The natural-run APK digest starts `d27a0e45`. The final local export starts `ecb19979` and includes the countdown text and rebuilt-hazard placement fixes. The exact final APK was installed in a fresh isolated AVD and repeated both aspect ratios, actual touch drag, identical paused frames, resume, and the v1 access check. That harness also exited zero with clean runtime logs. The initial emulator readings were 187,088 KiB PSS in the Grove and 194,391 KiB in Caverns. These are short samples of emulator process memory.

Mac Godot mounted the final iOS resource pack as its sole main pack and passed 16 checks for both stages, four event resources, scripts, visuals, the hazard relocation interface, and test exclusion. The installed iOS simulator engine libraries contain x86_64 only. Native iOS simulation on Apple Silicon needs an arm64 simulator library. Physical device and signed iPhone checks remain open.

```sh
bash scripts/build-android-debug.sh build/m12/native/release-candidate/MythbeastSurvivors-M12-debug.apk
"${GODOT_BIN:-godot}" --headless --path . \
  --export-pack iOS build/m12/native/release-candidate/MythbeastSurvivors-M12-iOS-resources.pck
```

The natural event run, OCR, screenshots and logs are under `build/m12/native/final/`. The final local exports and checksums are under `build/m12/native/release-candidate/`. [Desktop performance](M12_PERFORMANCE_REPORT.md)
