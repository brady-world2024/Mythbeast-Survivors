# M13 Test Report

## Godot regression

The milestone was tested with Godot 4.7.2 on a fresh copy that excluded editor imports, build outputs, and export credentials. Both commands imported the project, checked all 25 collision source textures against the generated occupancy catalog, and launched the main scene. Smoke profiles were disposable.

| Command or suite | Result |
| --- | --- |
| `bash scripts/test-godot.sh` | 42 suites, 1,762 checks, zero failures |
| `bash scripts/test-godot.sh --gate` | 35 suites, 1,430 checks, zero failures |
| Independent silhouette geometry | 334 checks |
| Runtime silhouette and projectile queries | 17 checks |
| Attack shape, swept contact and witness position | 23 checks |
| Damage, HUD, settings and haptic policy | 32 checks |
| Standalone live debug overlay | 3 checks |

The suites include the three playable characters, both worlds and difficulties, ten base abilities, two evolutions, four elite variants, treasure choices, both Bosses, the M12 discoveries and Echo Trial, progression settlement, and recovery of v1 and v2 profiles. Tests cover cold start, pause and release of touch, repeated runs, health and invulnerability, false hits at transparent edges, source-frame changes, and fast attacks. See [collision evidence](M13_COLLISION_TEST_REPORT.md) and [performance](M13_PERFORMANCE_REPORT.md).

## Rendered gameplay

| Fixture | Result |
| --- | --- |
| Grove weapon and enemy combat | 39 checks, including actual Arcane Bolt, slime hit, defeat and retry |
| Grove Boss attacks | 27 checks, with stomp, charge and transformation captured |
| Caverns playthrough | 157 checks at the initial 432 × 768 screen, including real input dodges, both Boss phases, victory, Hard defeat and retry, and resized Bram and Lumi runs |
| Discoveries playthrough | 151 checks at 432 × 960, covering markers, event choices, Echo Trial success and timeout, and settlement |
| Settings and feedback | Nine checks and three frames showing actual settings, low health with a separate trailing fill, and healing |
| Collision lab | Authored near miss, authored contact, transparent hole, and a swept crossing inspected with the renderer |

The gameplay fixtures skip waits at encounter checkpoints, reposition some participants before attacks, and stage HP where documented in their logs. Input moves the hero through the measured dodges. These checks exercise production scenes and visual feedback. A complete unassisted play session is outside the recorded fixtures. The rendered images and per-fixture logs are under `build/m13/rendered/`. [Grove fixture](../tests/smoke/boss_attacks.gd) · [Caverns fixture](../tests/support/m11_playthrough.gd) · [Discoveries fixture](../tests/support/m12_playthrough.gd)

## Native validation

The Android APK is a signed local debug build. Signature, alignment, identity, and the manifest were checked during export. Its only requested permission is `android.permission.VIBRATE`. The package contains compiled source occupancy, damage resolution, and vibration code. Developer scripts and documentation are excluded.

The same APK installed and launched on a dedicated ARM64 Android 16 emulator in airplane mode with Wi-Fi and mobile data disabled. It opened the Grove at 1080 × 1920 and the Caverns at 1080 × 2400. A real swipe moved the hero, and comparing paused captures across two seconds showed the world stayed stopped. Foregrounding from the home screen required pressing Resume. Loading a disposable v1 profile preserved the balance, records, ranks and old audio settings. Touching Vibration Off wrote the new preference to the profile. The emulator run exited zero with no GDScript parse error, script error, or fatal Android exception. Physical vibration and mobile thermals await device testing.

The iOS preset exported a resource pack. A separate Godot process mounted only that pack and passed nine checks covering the app, both arena scenes, weapon scenes, Settings, the full mask catalog, and exclusion of tests. The installed debug engine template has an arm64 iPhone library and an x86_64-only simulator library. The host has the iPhone SDK. No connected iOS device and no configured Apple Team were available for a signed test. iPhone deployment and actual physical vibration are pending.

Package logs and local captures are under `build/m13/native/release-candidate/`.
