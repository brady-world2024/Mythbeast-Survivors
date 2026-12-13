# Save System

[SaveStore](../core/persistence/save_store.gd) reads `user://savegame.json` and its validated backup. A write serializes a temporary file, validates it by reading it back, preserves a usable prior snapshot, and replaces the primary. [ProgressionService](../core/persistence/progression_service.gd) publishes the new in-memory state only after the write succeeds.

M11 retains schema 2. It keeps the original `profile`, `settings`, and `settlement` sections and the M10 `character_progress` section with `unlocked_characters`, `last_selected_character`, and `records`.

Crystal Caverns uses its original catalog ID, `crystal_caverns`. Access is derived from existing Whispering Grove Normal victories. Difficulty and hero records are keyed independently within each stage. Stage and difficulty unlocks need no separate flags. Staged commits validate the exact serialized bytes and parse the snapshot before promotion. Fractional survival records retain JSON floating-point precision through the transaction and backup.

- A v1 primary or backup is read as a schema 2 in-memory snapshot. It defaults to Aster unlocked and selected. Merely opening a valid v1 save preserves its file bytes. A successful later transaction writes the upgraded schema.
- The migration retains existing Star Essence, permanent ranks, global stage records, difficulty progress, audio settings, comfort preference when present, and the last settlement ID.
- M13 adds an optional `settings.feedback` object. `vibration`, `damage_numbers`, and `hit_flash` default to true. `screen_shake` defaults to Low and accepts Off through High as integers 0 through 3. Missing or malformed values resolve to the defaults during load. Setting changes share the existing atomic settings transaction. [Preferences](../core/persistence/feedback_preferences.gd)
- The roster validates unlocks and the selected hero. Unknown and repeated IDs do not create new unlocks. An unavailable selection resolves to Aster. The record map retains recognized characters, stages and difficulties and normalizes malformed values like global records.
- A newer schema keeps its read-only protection. The primary and backup remain eligible for recovery according to their validated versions, and a future version in either location blocks a write.
- The record map is keyed by character ID, stage ID and difficulty ID. A record tracks best survival time, highest level, most enemies defeated, and successful clears. The service freezes the character at run start and updates the character and global records with the same function. Past global records stay intact. They have no inferred character.
- Victory or Defeat commits the records, earned currency and settlement ID together. A failed save retains the validated outcome for retry and repeated settlement cannot add another clear or reward.
- Run-only skills, companion instances, talent counters, current HP, and queued chest rewards do not persist. The current timeline supplies a survival record. A separate fastest Boss time is outside the current measurements.

[Old save fixture](../tests/fixtures/m5-profile-v1.json) · [Migration checks](../tests/smoke/character_migration.gd) · [Unlock checks](../tests/smoke/character_unlocks.gd) · [Record checks](../tests/smoke/character_records.gd)
