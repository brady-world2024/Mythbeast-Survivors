# M8 Readiness Audit

Audited on 2026-11-30 NZDT. M8 starts from local commit `e8eff18`, which includes M7 merge `70c003f` and the subsequent boss music and audio test update. The checkout was clean. M8 is isolated on `chore/m8-closed-beta`.

The tracked project guide is `README`. The source checkout contained no tracked `docs/`, `AGENTS.md`, or `.agents/skills/` at the baseline. The companion project kit and historical local M7 reports supplied project guidance. Historical architecture, save, art, UI, build, device, and readiness records were consulted where available. Files absent from the tracked baseline cannot establish a build or device result.

| M7 checkpoint | Evidence and status |
| --- | --- |
| Android build and signing | Existing `build/android/MythbeastSurvivors-debug.apk` is an ARM64 Android 7.0+ debug APK. Its observed SHA-256 is `c189ad9ab981c20054908e01a0015ac5088e659af04852920af3504ecf4c48af`, matching the M7 report. The M7 report recorded v2/v3 signing, no requested permissions, and 16 KiB ZIP alignment. |
| Android install and launch | Historical logs and captures in `build/logs/android-emulator/` show API 36 emulator install, update, and launch. The post-M7 source was also installed and launched in a separate emulator before M8. |
| Android gameplay and offline operation | M7 emulator evidence includes an offline startup, stage navigation, movement, combat, an upgrade card, safe pause on background, and touch release. A complete native Boss clear was unverified. |
| Android save persistence | M7 retained settings during a same-version reinstall and retained an offline permanent upgrade after restart. A version-incremented update is an M8 check. |
| Android performance | M7 emulator cold activity launch samples were 1,655 and 1,495 ms. Arena PSS was 187,601 KiB paused and 196,501 KiB active. Usable frame intervals and physical-device performance were unavailable. |
| Known Android issue | Packaging warned about an orphan themed-icon resource and M7 recorded two non-exported providers sharing a generated authority. Emulator install succeeded. Physical launcher and compatibility remain open. |
| Physical Android | No physical Android target appeared in the local ADB inventory. No physical M7 gameplay, offline, touch, audio, or thermal acceptance was recorded. |
| iOS configuration | Preset, project-only export wrapper, arm64 template, and iOS 15.0 deployment minimum are present. Xcode 26.4 and device SDK 26.4 are available on this Mac. |
| iOS export and signing | Historical blank-Team export returned `App Store Team ID not specified`. The unsigned toolchain probe established compiler availability only. No actual game project, game compilation, signature, archive, or TestFlight artifact was verified. The local signing inventory reported zero valid code-signing identities. Membership and App Store Connect access are unverified. |
| Physical iPhone | `xcrun devicectl list devices` returned zero rows. Native install, launch, touch, offline gameplay, saves, and performance were unverified. |

The development host has Godot 4.7.2 Standard, matching Android and iOS export templates, Java 17, Android API 36 tools and an installed ARM64 Android 16 system image. Existing tools are reused. No production credentials or account access were assumed.
