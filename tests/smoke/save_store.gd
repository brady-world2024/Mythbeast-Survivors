extends SceneTree

const STORE_PATH := "res://core/persistence/save_store.gd"
const SaveStore := preload("res://core/persistence/save_store.gd")
const ProgressionService := preload("res://core/persistence/progression_service.gd")
const M5_PROFILE := "res://tests/fixtures/m5-profile-v1.json"

var _store_script: GDScript
var _root: String
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not ResourceLoader.exists(STORE_PATH):
		_check(false, "The offline save store is available")
		_finish()
		return
	_store_script = load(STORE_PATH)
	if not _check(_store_script != null, "The save store loads"):
		_finish()
		return
	var temporary := FileAccess.create_temp(FileAccess.WRITE, "mythbeast-save-test", "tmp", true)
	if not _check(temporary != null, "The test has isolated temporary storage"):
		_finish()
		return
	var marker := temporary.get_path_absolute()
	temporary.close()
	_root = marker + ".fixtures"
	DirAccess.remove_absolute(marker)
	DirAccess.make_dir_absolute(_root)
	_test_round_trip()
	_test_fractional_timer()
	_test_m5_profile()
	_test_optional_and_invalid_fields()
	_test_corruption_and_recovery()
	_test_unsupported_schema()
	_test_failed_write()
	for filename in DirAccess.get_files_at(_root):
		DirAccess.remove_absolute(_root.path_join(filename))
	DirAccess.remove_absolute(_root)
	_finish()


func _test_round_trip() -> void:
	var path := _root.path_join("round-trip.json")
	var store = _store_script.new(path)
	var snapshot: Dictionary = store.load_snapshot()
	_check(store.load_status == &"new" and FileAccess.file_exists(path), "First load creates a versioned primary")
	_check(snapshot.schema_version == SaveStore.SCHEMA_VERSION and snapshot.profile.star_essence == 0 and snapshot.settlement.last_run_id == 0,
		"First load starts with an empty profile and settlement history")
	_check(is_equal_approx(snapshot.settings.music_volume, 0.43) and is_equal_approx(snapshot.settings.sfx_volume, 0.8),
		"First load preserves the authored audio balance")
	snapshot.profile.star_essence = 126
	snapshot.profile.permanent_upgrades = {"arcane_focus": 4, "windstep_boots": 1}
	snapshot.profile.best_records = {"whispering_grove": {"hard": {
		"highest_level": 9, "enemies_defeated": 42, "survival_seconds": 180.0, "clears": 2,
	}}}
	snapshot.settings.music_volume = 0.0
	snapshot.settings.sfx_volume = 0.65
	snapshot.settlement.last_run_id = 27
	_check(store.save_snapshot(snapshot), "A valid profile snapshot commits")
	var reopened = _store_script.new(path)
	var recovered: Dictionary = reopened.load_snapshot()
	_check(reopened.load_status == &"loaded" and recovered == snapshot,
		"A fresh store reloads currency, ranks, records, audio and the settlement marker")
	var backup = _store_script.new(path + ".bak")
	var previous: Dictionary = backup.load_snapshot()
	_check(backup.load_status == &"loaded" and previous.profile.star_essence == 0,
		"The previous valid snapshot remains in the backup")


func _test_fractional_timer() -> void:
	var path := _root.path_join("fractional-timer.json")
	var store := SaveStore.new(path)
	var snapshot := store.load_snapshot()
	var survival := 0.0
	for frame in 62:
		survival += 1.0 / 60.0
	snapshot.profile.best_records = {"crystal_caverns": {"normal": {
		"highest_level": 1, "enemies_defeated": 1, "survival_seconds": survival, "clears": 0,
	}}}
	_check(store.save_snapshot(snapshot), "A fractional physics timer can be saved without rounding its record")
	var record: Dictionary = store.load_snapshot().profile.best_records.get("crystal_caverns", {}).get("normal", {})
	_check(absf(float(record.get("survival_seconds", 0.0)) - survival) < 1e-12,
		"Loading retains fractional survival time to JSON floating-point precision")
	snapshot.profile.star_essence = 3
	var backup := SaveStore.new(path + ".bak")
	_check(store.save_snapshot(snapshot) and backup.load_snapshot().profile.best_records.has("crystal_caverns"),
		"A subsequent commit can preserve a verified backup containing fractional records")


func _test_m5_profile() -> void:
	var path := _root.path_join("m5-profile.json")
	var original := FileAccess.get_file_as_string(M5_PROFILE)
	_write(path, original)
	var saved: Variant = JSON.parse_string(original)
	if not _check(saved is Dictionary, "The earlier M5 fixture is readable"):
		return

	var service := ProgressionService.new(path)
	_check(service.load_status == &"loaded" and FileAccess.get_file_as_string(path) == original,
		"Opening a valid M5 profile leaves its committed bytes alone")
	_check(service.balance() == 90 and service.can_start(&"whispering_grove", &"hard")
		and not bool(service.audio_settings().get("reduced_effects")),
		"The M5 balance, Hard unlock and default effects survive loading")

	var settings := service.audio_settings()
	_check(service.set_settings(settings.music_volume, settings.sfx_volume, true),
		"The current version writes the legacy profile with a changed effects preference")
	var reopened := ProgressionService.new(path)
	var current: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(current is Dictionary and current.schema_version == SaveStore.SCHEMA_VERSION
		and current.profile == saved.profile and current.settlement == saved.settlement,
		"Writing and reopening retain all legacy currency, ranks, records and settlement data")
	_check(reopened.can_start(&"whispering_grove", &"hard")
		and reopened.audio_settings() == {"music_volume": 0.31, "sfx_volume": 0.57, "reduced_effects": true},
		"Reopening retains the Hard unlock, volumes and added effects preference")


func _test_optional_and_invalid_fields() -> void:
	var path := _root.path_join("optional.json")
	_write(path, JSON.stringify({"schema_version": 1, "profile": {"star_essence": 23, "new_field": true}}))
	var store = _store_script.new(path)
	var snapshot: Dictionary = store.load_snapshot()
	_check(store.load_status == &"loaded" and snapshot.profile.star_essence == 23
		and snapshot.profile.permanent_upgrades.is_empty() and snapshot.profile.best_records.is_empty()
		and snapshot.settlement.last_run_id == 0, "Missing optional fields default without losing currency")
	var before := FileAccess.get_file_as_string(path)
	snapshot.profile.star_essence = -1
	_check(not store.save_snapshot(snapshot) and FileAccess.get_file_as_string(path) == before,
		"Out-of-range currency rejects a write without changing the primary")
	snapshot.profile.star_essence = 23
	snapshot.profile.permanent_upgrades["heartwood_vitality"] = 6
	_check(not store.save_snapshot(snapshot) and FileAccess.get_file_as_string(path) == before,
		"Ranks above the configured cap are rejected")
	var custom = _store_script.new(_root.path_join("custom.json"), {"test_upgrade": 2}, ["test_stage"], ["test_mode"])
	var custom_data: Dictionary = custom.load_snapshot()
	custom_data.profile.permanent_upgrades["test_upgrade"] = 2
	custom_data.profile.best_records["test_stage"] = {"test_mode": {"clears": 1}}
	_check(custom.save_snapshot(custom_data) and custom.load_snapshot().profile.best_records.test_stage.test_mode.clears == 1,
		"Save validation accepts registered future content")


func _test_corruption_and_recovery() -> void:
	var path := _root.path_join("recovery.json")
	var store = _store_script.new(path)
	var snapshot: Dictionary = store.load_snapshot()
	snapshot.profile.star_essence = 40
	var first_ok: bool = store.save_snapshot(snapshot)
	snapshot.profile.star_essence = 55
	_check(first_ok and store.save_snapshot(snapshot), "Recovery setup writes two distinct valid states")
	var corrupt := "{\"schema_version\":1,\"profile\":"
	_write(path, corrupt)
	var reopened = _store_script.new(path)
	var recovered: Dictionary = reopened.load_snapshot()
	_check(reopened.load_status == &"recovered" and recovered.profile.star_essence == 40
		and FileAccess.get_file_as_string(path) == corrupt, "Truncated JSON uses the last valid backup and leaves the damaged primary intact")
	recovered.profile.star_essence = 41
	_check(reopened.save_snapshot(recovered) and reopened.load_snapshot().profile.star_essence == 41,
		"A new transaction can commit after recovery")
	_check(_has_archive(path, corrupt), "Recovery archives the original damaged primary before replacement")
	var missing := _root.path_join("missing-primary.json")
	_write(missing + ".bak", JSON.stringify(recovered))
	var missing_store = _store_script.new(missing)
	_check(missing_store.load_snapshot().profile.star_essence == 41 and missing_store.load_status == &"recovered",
		"A missing primary can recover from a valid backup")
	var damaged := _root.path_join("damaged.json")
	_write(damaged, corrupt)
	var damaged_store = _store_script.new(damaged)
	var fallback: Dictionary = damaged_store.load_snapshot()
	_check(damaged_store.load_status == &"damaged" and fallback.profile.star_essence == 0
		and FileAccess.get_file_as_string(damaged) == corrupt, "An unrecoverable existing save is distinguished from first launch")
	_check(damaged_store.save_snapshot(fallback) and _has_archive(damaged, corrupt),
		"Recovering with defaults preserves the original data on the first write")


func _test_unsupported_schema() -> void:
	var path := _root.path_join("future-version.json")
	var future := JSON.stringify({"schema_version": SaveStore.SCHEMA_VERSION + 1, "profile": {"star_essence": 123}})
	_write(path, future)
	var store = _store_script.new(path)
	var snapshot: Dictionary = store.load_snapshot()
	_check(store.load_status == &"unsupported" and not store.save_snapshot(snapshot)
		and FileAccess.get_file_as_string(path) == future, "An unsupported future schema is read-only and is never replaced")


func _test_failed_write() -> void:
	var path := _root.path_join("failed-write.json")
	var store = _store_script.new(path)
	var snapshot: Dictionary = store.load_snapshot()
	var prior := FileAccess.get_file_as_string(path)
	DirAccess.make_dir_absolute(path + ".tmp")
	snapshot.profile.star_essence = 10
	_check(not store.save_snapshot(snapshot) and FileAccess.get_file_as_string(path) == prior,
		"An unavailable temporary file fails without changing the primary data")
	DirAccess.remove_absolute(path + ".tmp")
	_check(store.save_snapshot(snapshot) and store.load_snapshot().profile.star_essence == 10,
		"A retry can commit after the file is writable again")


func _has_archive(path: String, expected: String) -> bool:
	for filename in DirAccess.get_files_at(_root):
		if filename.begins_with(path.get_file() + ".corrupt.") and FileAccess.get_file_as_string(_root.path_join(filename)) == expected:
			return true
	return false


func _write(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(content)
		file.close()


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
	return condition


func _finish() -> void:
	print("Save store smoke: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
