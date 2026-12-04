# M8 Test Report

Date: 2026-11-30 NZDT. Godot 4.7.2 Standard, macOS on Apple M4. Native coverage used two independent disposable Android 16 API 36 ARM64 images, SwiftShader and Compatibility rendering, with audio output disabled. Logs and generated artifacts are local under `build/m8/`.

## Regression and rendering

| Command or suite family | Result |
| --- | --- |
| Baseline `bash scripts/test-godot.sh` | 15 suites, 421 checks, 0 failures |
| Baseline `bash scripts/test-godot.sh --gate` | 7 suites, 97 checks, 0 failures |
| Final `bash scripts/test-godot.sh` from the verification copy | 15 suites, 427 checks, 0 failures |
| Final `bash scripts/test-godot.sh --gate` from the verification copy | 8 suites, 125 checks, 0 failures |
| Save fixture and recovery within final regression | 28 checks, 0 failures. This includes six added real earlier-schema fixture checks. |
| Rendered Godot `foundation`, `combat`, `progression`, `survival`, `persistent_progression` | 5 suites, 189 checks, 0 failures. Game captures include real scenes staged by existing fixtures. |
| Shell syntax and player-content scan | Three Bash scripts passed syntax. The runtime scan returned no CJK glyph matches. |

```sh
bash scripts/test-godot.sh --gate
bash scripts/test-godot.sh
bash -n scripts/build-android-debug.sh
bash -n scripts/export-ios.sh
bash -n scripts/test-godot.sh
rg --pcre2 -n '[\x{3040}-\x{30ff}\x{3400}-\x{4dbf}\x{4e00}-\x{9fff}\x{ac00}-\x{d7af}]' \
  --glob '!*.import' core features ui data assets project.godot export_presets.cfg
```

The language scan exits 1 when there are no matches. The full suite covers all six abilities, the 180-second active timeline, warnings and both Boss phases, victory, defeat and replay. Fixtures advance time and set combat conditions to cover boundaries. A complete three-minute native mobile victory was not performed.

## Native and save evidence

1. The first isolated AVD installed the original M7 0.1.0 / build 1 APK, started with a populated schema-1 profile, then accepted a same-signer build 2 probe via `adb install -r`. The file compared byte for byte after launch. Android showed 90 Star Essence, three rank-one upgrades, Hard and the previous records. The fixture included both volume values and Reduced Effects.
2. On that probe, flight mode was on and Wi-Fi and cellular data off. A swipe moved the hero. A real app switch returned to Paused and held the HUD clock at 00:03 until Resume. The Level Up panel showed usable choices. A 21-second defeat saved 9 enemies, Level 2 and settlement 6. The previous currency, ranks and preferences survived the cold restart. Under the 30-second reward rule that defeat earned zero. The first probe script overasserted a payout, then the saved data was correctly checked against the observed run.
3. On the same build, a 35 Star Essence purchase increased Heartwood Vitality to rank 2 and reduced 90 to 55. The saved purchase survived a second cold launch offline. This was disposable QA data.
4. The second isolated AVD installed M7 and then the exact final debug APK via `adb install -r`. Signing certificates matched. The populated pre-update file and the final post-update file compared byte for byte. The final package opened Main Menu and a separate cold startup reproduced it with airplane mode on, Wi-Fi/data off and no active default network. The same cold retest retained the save and entered stage selection and early combat using a touch swipe. One cached shader recompile warning appeared during the exact update launch and the renderer recovered.
5. The final APK passed v2/v3 verification, ZIP integrity, APK and ELF 16 KiB alignment, identifier and version checks, zero requested permissions, backup flag, active adaptive icon XML, 154 import/remap references and three packaged notices. The AAPT2 warning and provider duplication are tracked separately.

Commands included `apksigner verify --verbose`, `zipalign -c -P 16 4`, `aapt2 dump badging`, `aapt2 dump permissions`, `aapt2 dump xmltree`, `adb install -r`, `adb shell am start -W`, `adb shell dumpsys connectivity`, and `cmp` on copies of disposable profile files. Relevant logs are `final-android-*.log`, `final-native-*.log`, `final-offline-*.log`, and `native-play.log`.

## Performance

Desktop capture: 540 × 960 Compatibility window, VSync disabled, 60 FPS cap, 180 frame intervals per scenario after warmup. The real App menu uses the existing normal quit path. Arena fixtures use a fixed enemy mix, scripted movement and scheduled projectiles. Boss phase is checked at both ends of the sample. Separate fixtures test warnings and actual victory behavior.

| Scenario | Median ms | P95 ms | Max ms | Peak draw calls | Godot static MiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| Main Menu | 16.63 | 17.55 | 21.08 | 85 | 37.96 |
| Idle arena | 16.67 | 17.58 | 18.51 | 79 | 35.71 |
| 10 enemies | 16.64 | 17.77 | 18.76 | 245 | 36.60 |
| 20 enemies | 16.61 | 18.07 | 18.90 | 291 | 36.93 |
| 28 enemies | 16.64 | 18.23 | 18.89 | 325 | 37.26 |
| 28 enemies, Reduced Effects | 16.64 | 17.56 | 17.91 | 173 | 36.73 |
| Boss phase 1 | 16.63 | 17.38 | 18.07 | 107 | 36.09 |
| Boss phase 2 | 16.63 | 17.59 | 19.44 | 119 | 36.10 |

The capped desktop averages were approximately 60.4 FPS, with the conditions above. The presentation smoke observed 159 nodes after each of four replacements and checked cleanup of the prior arena. This monitors scene structure. It does not establish process-memory stability over a long mobile session.

```sh
mkdir -p build/m8/perf-profiles
export MYTHBEAST_TEST_SAVE_DIR="$PWD/build/m8/perf-profiles"
"${GODOT_BIN:-godot}" --path . --resolution 540x960 --disable-vsync --max-fps 60 \
  --quit-after 880 --script res://tests/support/performance_probe.gd -- 28 reduced
```

Use `menu`, `-1`, `10`, `20`, `28`, `0 phase1`, and `0` after the separator for the other staged scenarios. Full monitor measurements are in `build/m8/logs/perf-*.log`.

Emulator samples: 924 ms for the first updated probe's cold activity launch, 1,277 ms for the exact candidate's initial update launch, 1,723 ms for its verified offline cold retest, and 138 ms for one resumed activity. Active arena PSS was 197,842 KiB on the probe. Android activity timing does not include verification of the first readable game screen. There is no usable emulator gameplay FPS or real CPU/GPU, thermal, or physical audio performance measurement. See the [device matrix](M8_DEVICE_MATRIX.md) for remaining QA.
