# M8 Release Candidate Report

**0.2.0-beta.1** uses native marketing version **0.2.0**, build **2**, and the existing package/bundle ID `io.github.bradyworld2024.mythbeastsurvivors`.

| Platform | Candidate status | Boundaries |
| --- | --- | --- |
| Android local debug APK | Built, signed, verified, installed, launched, upgraded from M7 in place and cold-started and reached early combat with no active default network. Conditionally ready for an explicitly approved trusted pilot. | A physical Android device, native full Boss run, physical audio, safe areas and sustained performance remain open. The exact final APK's installation, cold startup and in-place update are verified separately from the longer offline gameplay run on the build 2 probe. |
| Android release APK / Google Play AAB | Workflow prepared. | An approved non-debug signing identity and/or Play upload key and applicable account are required. No release APK or signed AAB. |
| iOS development and TestFlight | Preset and workflow prepared. | Authorized Apple Team, signing identity/provisioning and an iPhone are required for native checks. Active membership and App Store Connect roles are required for TestFlight. The game Xcode project, archive and iPhone installation are pending. |
| Distribution | Local build and materials prepared. | Approval, a feedback destination and authorized tester/device access are pending. No builds uploaded, listings published, or people invited. |

## Android artifact

- `build/m8/MythbeastSurvivors-0.2.0-beta.1-debug.apk`, 31,571,529 bytes, ARM64, Android API 24 minimum, API 36 target, OpenGL ES 3.0 required.
- SHA-256 `3ab75a1da58273a33fa2b51dc65ea78fe6409e96068219e0eaec3b65ade6f255`. Verify with `cd build/m8 && shasum -a 256 -c SHA256SUMS`.
- Signature schemes v2/v3 and same certificate as M7. ZIP integrity, 16 KiB alignment, starter and Boss resources, music, all import and remap paths and included notices verified. Manifest requests zero permissions and disables Android backup.

## Acceptance snapshot

| Criterion | Evidence |
| --- | --- |
| Android install, launch, higher-version update | Passed on API 36 emulator with the exact APK. Physical validation is open. |
| iOS install and launch | Blocked by missing Apple Team and authorized signing and device. |
| Older progression survives update | Passed with a byte-identical populated schema-1 profile through build 1→2. A separate offline run and purchase committed on the probe. |
| Full three-minute flow, Boss and all six skills | Automated and desktop-rendered coverage passed. Full native three-minute clear is open. |
| Background and resume | Native probe returned paused, clock held and deliberate resume worked. Audio listening and physical interruption coverage are open. |
| Offline launch and saves | Exact candidate cold start and early combat passed with no default network. Offline combat, settlement and purchase persisted on the probe. |
| English portrait controls and art | Native emulator touch and capture review passed in 9:16 and tall settings. Physical QA and iPhone capture are open. |
| Severity and final regression | No P0/P1 observed in completed coverage. 427 full checks and 125 gate checks passed. See the [bug tracker](M8_BUG_TRACKER.md). |
| Tester support and store material | English guide, bug template, listing and seven local review captures prepared. Four are native Android. |
| Asset, privacy and approvals | Provenance and Android implementation reviewed, notices bundled. iOS archive audit, final disclosures, privacy contact/URL, support route and distribution approvals are pending. |

Read the [M7 baseline](M8_READINESS_AUDIT.md), [test report](M8_TEST_REPORT.md), [release gates](M8_RELEASE_GATES.md), and [device matrix](M8_DEVICE_MATRIX.md) together. Before a later public milestone, complete physical device and update coverage, approved signed channel artifacts, store captures and questionnaires, any account-specific testing eligibility, and release approval.
