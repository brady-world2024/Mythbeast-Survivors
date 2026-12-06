# M10 Baseline Audit

M10 starts from GitHub main at `27f9f49`, the M9 merge. The checkout was clean and its tree matched the verified M9 feature tip. The local feature branch is `feat/m10-playable-characters`.

| Area | Observed M9 behavior |
| --- | --- |
| Player | One reusable Player scene points to Grove Keeper. It instantiates one authored chibi visual, uses the same collision and touch movement, and has 100 base HP, movement speed 190, and 0.45 seconds of hit invulnerability. |
| Abilities | The global catalog seeds Arcane Bolt at rank one, so all runs start with it. RunAbilities owns six base slots and two evolution slots, and Healing Sprite already owns one reusable companion effect. |
| Combat | BasicAttack chooses targets and spawns Arcane Bolt. Existing damage, targeting, status and projectile paths are shared by regular enemies, elites and the guardian. |
| Navigation | Play opens stages. The application holds the active stage and difficulty to restart the arena. The arena applies permanent bonuses during its ready callback. |
| Save | SaveStore validates schema 1 and uses staged writes and a backup. ProgressionService owns currency, purchases, global stage records and retry-safe terminal settlement. There are no character fields or run-specific character IDs. |
| Evidence | M9 Android 16 emulator tests covered two portrait dimensions, offline early battle and Emerald Slime. M9 physical device and iOS playback remained open. |

The project uses generated editor imports for SVGs and has no engine add-ons or runtime network dependency. The optional game design, art direction, UI guidelines and save system documents named in the specification are absent at this baseline. The live scenes, existing system guides, game balance, asset manifest and M8/M9 test reports provide the corresponding current reference.

## Baseline verification

Godot `4.7.2.stable.official.ed1daf0bf` ran against a fresh archive of GitHub main. The wrapper imported resources, launched the configured main scene and assigned a disposable directory to automated saves.

| Command | Exit | Result |
| --- | --- | --- |
| `GODOT_BIN=<local Godot 4.7.2> bash scripts/test-godot.sh` | 0 | 20 suites, 621 checks, zero failures |
| `GODOT_BIN=<local Godot 4.7.2> bash scripts/test-godot.sh --gate` | 0 | 13 suites, 300 checks, zero failures |

The baseline logs contain no missing resources or runtime errors. Save coverage includes loading prior progress, validation and backup recovery. Evidence is kept locally in `build/m10/logs/baseline-full.log` and `build/m10/logs/baseline-gate.log`.
