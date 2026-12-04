# Versioning and Releases

| Identity | M7 baseline | M8 candidate |
| --- | --- | --- |
| Candidate label | M7 debug | `0.2.0-beta.1` |
| Marketing version | `0.1.0` | `0.2.0` |
| Internal build number | 1 | 2 |
| Android `versionCode` | 1 | 2 |
| iOS `CFBundleVersion` (configured) | 1 | 2 |
| Android package and iOS bundle ID | `io.github.bradyworld2024.mythbeastsurvivors` | Same |
| Display name | Mythbeast Survivors | Mythbeast Survivors |
| Save schema | 1 | 1 |

The prerelease suffix identifies local artifacts, release notes, and tester reports. Both platforms derive the numeric marketing version from `project.godot`. Build counters are explicit in `export_presets.cfg`. Increase both counters before the next delivered build. The candidate focuses on versioned update verification, offline regression, and mobile test readiness for the existing Whispering Grove.

Android updates need the same package and a compatible signer and increase the version code. An APK signed with the local debug key can update only a compatible debug installation. An independently signed direct release or Play-delivered build may need a different migration path. Verify the actual installed signing identity before promising a data-preserving update. Keep keys and passwords in private local storage. iOS updates require compatible bundle ID, team/provisioning, and distribution identity.

Android normally rejects a downgrade. Treat rollback as a forward fix with a larger build number. Preserve schema-1 snapshots and avoid uninstalling or clearing application data. iOS test builds require valid provisioning, and TestFlight delivery follows the selected App Store Connect build. In-progress runs are transient. Committed progression, unlocks, records, volume, and effects settings are retained on a compatible update.

## Local workflow

Use the Godot 4.7.2 Standard editor and matching export templates. Set `GODOT_BIN` if the editor is outside `PATH`. Use a separate rebuild path to preserve the verified candidate and its checksum. Follow the platform workflows for signing and artifact checks.

```sh
rg 'config/version|version/code|application/(version|short_version)|package/unique_name|application/bundle_identifier' project.godot export_presets.cfg
bash scripts/test-godot.sh --gate
bash scripts/test-godot.sh
bash scripts/build-android-debug.sh build/m8/rebuild/MythbeastSurvivors-0.2.0-beta.1-debug.apk
shasum -a 256 build/m8/rebuild/MythbeastSurvivors-0.2.0-beta.1-debug.apk
```

The Android debug APK, release APK, Play AAB, iOS development app and TestFlight archive are distinct deliverables. See [Android beta](M8_ANDROID_BETA.md) and [iOS beta](M8_IOS_BETA.md) for their prerequisites and verification.
