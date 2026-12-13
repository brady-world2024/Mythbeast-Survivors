# Project Architecture

Mythbeast Survivors is an offline Godot 4 game with a 540 × 960 logical viewport, Compatibility rendering, and native Android and iOS scenes. A run lives under a replaceable stage scene. One application scene owns navigation, audio, and the local profile. [Project settings](../project.godot) · [Application scene](../core/app/app.tscn)

## Ownership

| Layer | Owns | Main entry points |
| --- | --- | --- |
| Application | Screen routing, character, stage and difficulty selection, profile service, settings, and the current scene. | [App](../core/app/app.gd) |
| Arena and encounter | World pause, input routing, the pickup and modal queues, terminal results, and settlement calls. The timeline owns survival time and encounter phase. The spawner owns wave placement and the elite schedule. The field owns environmental hazards. | [Shared arena](../features/levels/whispering_grove/whispering_grove.gd) · [RunTimeline](../features/levels/run_timeline.gd) · [WaveSpawner](../features/enemies/wave_spawner.gd) · [HazardField](../features/levels/hazards/hazard_field.gd) |
| Player and combat | Movement, incoming damage, character starters and talents, ability ranks, evolutions, targeting, projectiles, health, and status. Authored Godot Resources hold reusable tuning. Each run owns its mutable combat state. | [Player](../features/player/player.gd) · [Ability system](ABILITY_SYSTEM.md) · [Combat architecture](COMBAT_ARCHITECTURE.md) |
| Local run progression | Collected XP, level thresholds, pending XP choices, and the ledger and eligibility for chest rewards. | [Progression](../features/progression/progression.gd) · [TreasureRewards](../features/progression/treasure_rewards.gd) |
| UI and feedback | HUD, card rendering, accessible input, damage numbers, animations, and audio. The shared picker displays a card list and emits the selected ID. The caller owns selection validity and applies the result. | [UpgradePicker](../ui/screens/upgrade_picker.gd) · [UpgradeCard](../ui/components/upgrade_card.gd) · [CombatFeedback](../features/presentation/combat_feedback.gd) · [AudioFeedback](../core/audio/audio_feedback.gd) |
| Persistent progression | Star Essence, permanent ranks, hero unlocks and preference, global and hero records, settings, run IDs, and atomic settlement. | [ProgressionService](../core/persistence/progression_service.gd) · [SaveStore](../core/persistence/save_store.gd) |

## Run and modal flow

Stage catalog resources hold presentation and unlock requirements. Level resources hold encounter data. The thin Caverns scene inherits the first arena scene, supplying its level definition. Environment coverage, boss lifecycle and hazard scheduling use common interfaces. [Level system](LEVEL_SYSTEM.md) · [Boss system](BOSS_SYSTEM.md)

An EventDirector reads the level pool and advances on the existing active clock. Separate schedule and placement helpers keep selection reproducible and positions bounded. Trial of Echoes reuses WaveSpawner and the shared elite/XP path. The arena remains the only owner of blocking pickers and award settlement. [Random event system](RANDOM_EVENT_SYSTEM.md)

1. The app obtains a run configuration from `ProgressionService.begin_run()`, creates the configured stage scene, and passes it the configuration and settlement callback. The service binds the confirmed, unlocked character to that run ID. The arena configures the shared Player before tree entry so starters, visuals and talents initialize once with the permanent bonuses. [Character System](CHARACTER_SYSTEM.md)
2. Combat actors update through the pausable world. Their visible body sprite supplies an occupancy mask for body movement and attack queries. Health resolves confirmed damage, drives the HUD, and emits the result consumed by combat feedback. Enemy depletion enters the arena's one-shot reward path. Elite depletion can also create a chest. Administrative dismissal bypasses combat reward signals. [Collision architecture](COLLISION_ARCHITECTURE.md)
3. XP and chest pickups may arrive in the same physics step. The arena defers modal presentation until that step completes, then gives pending XP choices priority and drains collected chests in order. Its upgrade and treasure panels reuse `UpgradePicker`. The picker locks on the first press and invalidates stale deferred presses when dismissed. The arena independently verifies the offered ID and active modal. Its pause ownership remains in force until all pending choices are resolved. The boss introduction is a timeline phase with its own visibility timer.
4. Victory and defeat close the active picker, freeze settlement inputs, stop combat effects, and show the receipt. The app removes the old scene on exit or restart. Each new arena creates fresh character talent, encounter, XP, ability, evolution, and treasure state. [Treasure rewards and modal details](M9_TREASURE_CHESTS.md)

## Presentation and audio

The screen layer subscribes to gameplay state and formats player-visible English through the localization catalog and `tr()`. The 2D world draws attack warnings and transient effects. Reduced Effects trims cosmetic motion and accents while keeping combat warnings and the same gameplay rules. [English catalog](../data/localization/english.gd) · [Comfort preference](../features/presentation/comfort.gd)

Accepted HP loss owns injury accents, haptics, enemy health bars, and player health feedback. The arena suspends transient feedback on modal interruptions, backgrounding, and terminal transitions. The app owns persistent vibration, shake, numbers, and flash preferences. [M13 feedback](M13_COMBAT_FEEDBACK.md)

`Feedback.sound()` sends a cue to the app-owned `AudioFeedback` node. One music channel and four prioritized, rate-limited effects voices use separate `Music` and `SFX` buses. An elite appearance reuses `boss_phase` with the current music. The actual boss introduction requests the boss track. Evolution selection reuses `chain`, chest collection reuses `purchase`, and chest confirmation uses `upgrade_pick`. [Feedback adapter](../features/presentation/feedback.gd) · [Bus layout](../default_bus_layout.tres)

## Persistence boundary

The arena records chest essence in memory and supplies it with the run result. `ProgressionService.settle()` validates the active run ID and result, computes the existing difficulty-adjusted base reward, and allocates available currency room to chest essence before the base reward. A failed write keeps the first validated outcome available for an exact retry. An already-settled run ID returns a duplicate receipt without granting currency again. [Settlement implementation](../core/persistence/progression_service.gd)

`SaveStore` uses version 2 of `user://savegame.json`, a verified temporary write, and a validated backup. The saved profile contains the balance, permanent ranks, global records, settings, and the last settled run ID. Version 2 adds hero unlocks, selection and per-character records. Existing version 1 data migrates on read and is written on the next successful transaction. [Save System](SAVE_SYSTEM.md) The current run's abilities, evolutions, buffs, encounter progress, and chest queue stay in the stage scene. [Local save implementation](../core/persistence/save_store.gd)
