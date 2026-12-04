# M8 Release Gates

M8 stabilizes the existing offline game. Candidates retain one playable stage, the existing encounters and abilities, stable app identifiers, and schema-1 saves.

| Severity | Examples | Gate |
| --- | --- | --- |
| P0 | Startup or sustained crash, corrupt or lost valid saves, duplicate rewards, unusable controls, impossible run completion | Zero unresolved release blockers. |
| P1 | Broken Boss phase, severe responsiveness, repeated audio/lifecycle failure, serious progress or layout issue | Zero unresolved issues that materially affect core play or committed data. |
| P2 | Intermittent visual defect, minor layout or animation problem | Document evidence and impact. |
| P3 | Cosmetic or copy polish | Record and prioritize in normal triage. |

| Gate | Pass evidence |
| --- | --- |
| Functional | Fresh import and startup, critical gate and full regression, offline core play, six abilities, both Boss phases, and replay. Exceptions require written impact and evidence. |
| Saves | Supported old schema opens with preserved progress, settings and records; writes and restarts preserve state; recovery and transaction checks pass. Test a same-ID, same-signer, strictly newer native update without uninstalling. |
| Artifact | Correct build type, versions, ID, integrity, permissions, local dependencies, and signing. Install and launch through the intended method. |
| Devices | Record emulator coverage separately. Physical-device visual, touch, audio, lifecycle, and performance checks are required for unrestricted platform acceptance. |
| Rights and privacy | Review asset rights, runtime data and distribution trail. Resolve distribution-blocking gaps. |
| Feedback and distribution | Accurate English instructions and approved feedback destination. Obtain explicit approval before upload, distribution or invitations. |

A local candidate may be conditionally ready when gaps are documented. A platform stays blocked when its intended artifact or required signing cannot be produced. M8 stops before external distribution and public release.
