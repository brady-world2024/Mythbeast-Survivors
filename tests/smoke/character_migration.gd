extends SceneTree

const ProgressionService := preload("res://core/persistence/progression_service.gd")
const SaveStore := preload("res://core/persistence/save_store.gd")
const M5_PROFILE := "res://tests/fixtures/m5-profile-v1.json"
const ASTER := &"aster"
const BRAM := &"bram"
const LUMI := &"lumi"

var _directory: String
var _legacy: String
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var marker := FileAccess.create_temp(FileAccess.WRITE, "mythbeast-migration", "tmp")
	if not _check(marker != null, "The engine can allocate an isolated migration path"):
		_finish()
		return
	_directory = marker.get_path_absolute() + ".fixtures"
	marker.close()
	_legacy = FileAccess.get_file_as_string(M5_PROFILE)
	if not _check(DirAccess.make_dir_absolute(_directory) == OK and not _legacy.is_empty(),
		"An isolated save directory and the original M5 fixture are available"):
		_finish()
		return
	_check_new_schema()
	_check_lazy_migration()
	_check_malformed_characters()
	_check_legacy_backup()
	_check_future_peer(true)
	_check_future_peer(false)
	_finish()


func _check_new_schema() -> void:
	var path := _directory.path_join("fresh.json")
	var store := SaveStore.new(path)
	var snapshot := store.load_snapshot()
	_check(store.load_status == &"new" and snapshot.get("schema_version") == 2
		and _raw(path).get("schema_version") == 2, "A fresh save writes schema 2")
	_check(_character_progress(snapshot) == _defaults(), "A fresh profile contains the default hero and empty character records")


func _check_lazy_migration() -> void:
	var path := _directory.path_join("legacy.json")
	if not _check(_write(path, _legacy), "The older fixture bytes are copied into the test directory"):
		return
	var original := _raw(path)
	var store := SaveStore.new(path)
	var migrated := store.load_snapshot()
	var serialized: Dictionary = JSON.parse_string(JSON.stringify(migrated))
	_check(store.load_status == &"loaded" and migrated.get("schema_version") == 2
		and _character_progress(migrated) == _defaults(),
		"Schema 1 loads as canonical schema 2 with Aster and no invented character records")
	_check(serialized.profile == original.profile and serialized.settlement == original.settlement
		and is_equal_approx(migrated.settings.music_volume, 0.31)
		and is_equal_approx(migrated.settings.sfx_volume, 0.57) and not migrated.settings.reduced_effects,
		"Migration preserves the M5 balance, ranks, global records, settlement ID and settings")
	_check(FileAccess.get_file_as_string(path) == _legacy and not FileAccess.file_exists(path + ".bak"),
		"Reading the legacy profile does not rewrite it or create a backup")
	var again := SaveStore.new(path).load_snapshot()
	_check(again == migrated and FileAccess.get_file_as_string(path) == _legacy, "Repeated reads migrate identically")
	var service: RefCounted = ProgressionService.new(path)
	_check(service.call("can_start", &"whispering_grove", &"hard"), "The legacy global clear still unlocks Hard")
	var blocked := path + ".tmp"
	if _check(DirAccess.make_dir_absolute(blocked) == OK, "The first migrated save can be blocked"):
		_check(not service.call("set_settings", 0.31, 0.57, true)
			and FileAccess.get_file_as_string(path) == _legacy,
			"An unsuccessful first transaction leaves the original schema 1 bytes intact")
		DirAccess.remove_absolute(blocked)
	_check(service.call("set_settings", 0.31, 0.57, true), "A valid settings transaction durably writes the migrated save")
	var committed := _raw(path)
	_check(committed.get("schema_version") == 2 and committed.get("profile") == original.profile
		and committed.get("settlement") == original.settlement and _character_progress(committed) == _defaults(),
		"The first durable v2 write keeps all unrelated profile values")
	var backup := SaveStore.new(path + ".bak").load_snapshot()
	_check(backup.profile == migrated.profile and backup.settlement == migrated.settlement
		and backup.settings == migrated.settings and _character_progress(backup) == _defaults(),
		"The previous committed state remains recoverable after migration")
	var committed_bytes := FileAccess.get_file_as_string(path)
	var reopened := SaveStore.new(path).load_snapshot()
	_check(reopened.get("schema_version") == 2 and reopened.settings.reduced_effects
		and FileAccess.get_file_as_string(path) == committed_bytes,
		"A later read of the committed v2 file neither migrates again nor rewrites it")


func _check_malformed_characters() -> void:
	var path := _directory.path_join("malformed-characters.json")
	var snapshot := SaveStore.default_snapshot()
	snapshot["schema_version"] = 2
	snapshot.profile.star_essence = 89
	snapshot["character_progress"] = {
		"unlocked_characters": ["bram", "typo", 4, {}, "bram"],
		"last_selected_character": "lumi",
		"records": false,
	}
	if not _check(_write(path, JSON.stringify(snapshot)), "A character-field corruption fixture is isolated"):
		return
	var store := SaveStore.new(path)
	var restored := store.load_snapshot()
	var progress := _character_progress(restored)
	var unlocked: Array = progress.get("unlocked_characters", [])
	_check(store.load_status == &"loaded" and restored.profile.star_essence == 89,
		"Invalid character data does not discard otherwise valid currency")
	_check(unlocked.size() == 2 and unlocked.has("aster") and unlocked.has("bram")
		and progress.get("last_selected_character") == "aster" and progress.get("records") == {},
		"Unknown and duplicate unlocks are pruned, Aster stays unlocked, and a locked selection falls back")
	var service: RefCounted = ProgressionService.new(path)
	if service.has_method("select_character"):
		_check(service.call("character_unlocked", BRAM) and not service.call("character_unlocked", LUMI)
			and service.call("selected_character_id") == ASTER,
			"Service reads reflect the validated unlock and selection state")


func _check_legacy_backup() -> void:
	var path := _directory.path_join("legacy-backup.json")
	if not _check(_write(path + ".bak", _legacy), "The schema 1 backup fixture is available"):
		return
	var store := SaveStore.new(path)
	var recovered := store.load_snapshot()
	_check(store.load_status == &"recovered" and recovered.profile.star_essence == 90
		and _character_progress(recovered) == _defaults() and not FileAccess.file_exists(path)
		and FileAccess.get_file_as_string(path + ".bak") == _legacy,
		"A missing primary recovers from and lazily migrates a legacy backup")


func _check_future_peer(future_primary: bool) -> void:
	var path := _directory.path_join("future-primary.json" if future_primary else "future-backup.json")
	var future := JSON.stringify({"schema_version": 3, "profile": {"star_essence": 999}, "future_data": ["keep"]})
	var primary := future if future_primary else _legacy
	var backup := _legacy if future_primary else future
	if not _check(_write(path, primary) and _write(path + ".bak", backup), "Both generations are available for future-version protection"):
		return
	var store := SaveStore.new(path)
	var fallback := store.load_snapshot()
	_check(store.load_status == &"unsupported" and fallback.profile.star_essence == 90
		and _character_progress(fallback) == _defaults(), "A future peer exposes the compatible fallback read-only")
	_check(not store.save_snapshot(fallback) and FileAccess.get_file_as_string(path) == primary
		and FileAccess.get_file_as_string(path + ".bak") == backup, "Future primary and backup files are never overwritten")


func _character_progress(snapshot: Dictionary) -> Dictionary:
	return snapshot.get("character_progress", {})


func _defaults() -> Dictionary:
	return {"unlocked_characters": ["aster"], "last_selected_character": "aster", "records": {}}


func _raw(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _write(path: String, content: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var wrote := file.store_string(content)
	file.close()
	return wrote


func _check(condition: bool, description: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(description)
	return condition


func _finish() -> void:
	if DirAccess.dir_exists_absolute(_directory):
		for filename in DirAccess.get_files_at(_directory):
			DirAccess.remove_absolute(_directory.path_join(filename))
		DirAccess.remove_absolute(_directory)
	print("Character migration fixture: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
