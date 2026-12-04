# Mythbeast Survivors Task Status

M8 candidate 0.2.0-beta.1 uses product version 0.2.0 and native build 2. Android is conditionally ready for controlled testing. iOS development and TestFlight artifacts await Apple Team and signing prerequisites. M9 has not been started.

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
