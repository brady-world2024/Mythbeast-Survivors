extends SceneTree

const ProgressionService := preload("res://core/persistence/progression_service.gd")
const SaveStore := preload("res://core/persistence/save_store.gd")
const ASTER := &"aster"
const BRAM := &"bram"
const LUMI := &"lumi"
const GROVE := &"whispering_grove"
const NORMAL := &"normal"
const HARD := &"hard"

var _directory := ""
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var marker := FileAccess.create_temp(FileAccess.WRITE, "mythbeast-character-records", "tmp")
	if not _check(marker != null, "The engine can allocate an isolated record path"):
		_finish()
		return
	_directory = marker.get_path_absolute() + ".fixtures"
	marker.close()
	if not _check(DirAccess.make_dir_absolute(_directory) == OK, "The character record fixture directory exists"):
		_finish()
		return
	var path := _directory.path_join("record-tests.json")
	var profile := SaveStore.default_snapshot()
	profile.profile.star_essence = 250
	if not _check(SaveStore.new(path).save_snapshot(profile), "A disposable funded profile is available"):
		_finish()
		return
	var service: RefCounted = ProgressionService.new(path)
	if _check(service.has_method("character_record"), "The progression service provides per-character record lookup"):
		_check_legacy_records()
		_check_isolated_runs(service)
		_check_retry(service, path)
		_check_normalization()
	_finish()


func _check_legacy_records() -> void:
	var path := _directory.path_join("legacy.json")
	var fixture := FileAccess.get_file_as_string("res://tests/fixtures/m5-profile-v1.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _check(file != null and file.store_string(fixture), "The old global records fixture is copied"):
		return
	file.close()
	var service: RefCounted = ProgressionService.new(path)
	_check(service.call("record", GROVE, NORMAL).clears == 2 and _record(service, ASTER, NORMAL).is_empty()
		and FileAccess.get_file_as_string(path) == fixture, "Migration retains global results without attributing old clears to a hero")


func _check_isolated_runs(service: RefCounted) -> void:
	_check(service.call("purchase_character", BRAM, 75) == &"ok"
		and service.call("purchase_character", LUMI, 100) == &"ok", "Both alternate heroes are unlocked through the service")
	var run: Dictionary = service.call("begin_run", GROVE, NORMAL, BRAM)
	if not _check(run.get("character_id") == BRAM and service.call("select_character", LUMI) == &"ok",
		"The active Bram run is distinct from the new Lumi preference"):
		return
	var result: Dictionary = service.call("settle", run.run_id, true, 35, 9, 180.0, 10)
	var bram := _record(service, BRAM, NORMAL)
	_check(result.status == &"ok" and result.chest_essence == 10 and result.earned == 53
		and bram == _stats(9, 35, 180.0, 1) and _record(service, LUMI, NORMAL).is_empty()
		and service.call("record", GROVE, NORMAL) == bram,
		"One victory grants the chest payout and attributes both records to the active Bram run only")
	bram["clears"] = 50
	_check(_record(service, BRAM, NORMAL).get("clears") == 1,
		"Callers cannot modify the profile through a returned record")
	_check(service.call("settle", run.run_id, true, 35, 9, 180.0, 10).status == &"duplicate"
		and _record(service, BRAM, NORMAL).get("clears") == 1, "A repeated settlement cannot increment character clears")

	var stale: Dictionary = service.call("begin_run", GROVE, NORMAL, ASTER)
	run = service.call("begin_run", GROVE, NORMAL, LUMI)
	_check(service.call("settle", stale.run_id, true, 1000, 30, 180.0).status == &"invalid"
		and _record(service, ASTER, NORMAL).is_empty(), "Replacing a run invalidates its unsettled records")
	result = service.call("settle", run.run_id, false, 110, 11, 120.0)
	_check(result.status == &"ok" and _record(service, LUMI, NORMAL) == _stats(11, 110, 120.0, 0)
		and _record(service, BRAM, NORMAL) == _stats(9, 35, 180.0, 1)
		and service.call("record", GROVE, NORMAL) == _stats(11, 110, 180.0, 1),
		"Defeat updates the active Lumi's personal bests and the independent global bests")
	_check(_record(service, &"unknown_hero", NORMAL).is_empty()
		and service.call("character_record", BRAM, &"unknown_stage", NORMAL).is_empty(),
		"Missing character and stage combinations return an empty record")


func _check_retry(service: RefCounted, path: String) -> void:
	var run: Dictionary = service.call("begin_run", GROVE, HARD, BRAM)
	if not _check(run.get("character_id") == BRAM, "The Normal clear enables a separate Hard run"):
		return
	var block := path + ".tmp"
	if not _check(DirAccess.make_dir_absolute(block) == OK, "The record transaction can be interrupted"):
		return
	var previous_balance: int = service.call("balance")
	var prior := FileAccess.get_file_as_string(path)
	var result: Dictionary = service.call("settle", run.run_id, true, 90, 10, 180.0, 10)
	_check(result.status == &"save_failed" and service.call("balance") == previous_balance
		and _record(service, BRAM, HARD).is_empty() and service.call("record", GROVE, HARD).is_empty()
		and FileAccess.get_file_as_string(path) == prior, "A failed write publishes neither global nor character records, currency or run ID")
	_check(service.call("settle", run.run_id, true, 90, 10, 180.0, 11).status == &"invalid",
		"A retry cannot change the frozen payout")
	_check(DirAccess.remove_absolute(block) == OK and service.call("select_character", ASTER) == &"ok",
		"The save obstruction clears and the hero preference can change before retry")
	result = service.call("settle", run.run_id, true, 90, 10, 180.0, 10)
	var expected := _stats(10, 90, 180.0, 1)
	_check(result.status == &"ok" and result.chest_essence == 10 and _record(service, BRAM, HARD) == expected
		and _record(service, BRAM, NORMAL) == _stats(9, 35, 180.0, 1)
		and _record(service, ASTER, HARD).is_empty() and service.call("record", GROVE, HARD) == expected,
		"Retry credits Hard once to the captured Bram run, separately from his Normal record")
	var reopened: RefCounted = ProgressionService.new(path)
	_check(reopened.call("settle", run.run_id, true, 90, 10, 180.0, 10).status == &"duplicate"
		and _record(reopened, BRAM, HARD) == expected and _record(reopened, LUMI, NORMAL) == _stats(11, 110, 120.0, 0)
		and reopened.call("balance") == service.call("balance"),
		"Reopening retains character records and their settled run marker")


func _check_normalization() -> void:
	var path := _directory.path_join("malformed-records.json")
	var snapshot := SaveStore.default_snapshot()
	var good := _stats(7, 90, 101.5, 3)
	snapshot.character_progress.records = {
		"bram": {
			"whispering_grove": {
				"normal": good,
				"hard": {"highest_level": "9", "enemies_defeated": -2, "survival_seconds": "bad", "clears": 1.5},
				"unknown_difficulty": good,
			},
			"unknown_stage": {"normal": good},
		},
		"unknown_hero": {"whispering_grove": {"normal": good}},
	}
	var store := SaveStore.new(path)
	if not _check(store.save_snapshot(snapshot), "Character records pass through the validated save writer"):
		return
	var characters: Dictionary = store.load_snapshot().character_progress.records
	_check(characters.size() == 1 and characters.has("bram") and characters.bram.size() == 1
		and characters.bram.whispering_grove.size() == 2 and characters.bram.whispering_grove.normal == good
		and characters.bram.whispering_grove.hard == _stats(0, 0, 0.0, 0),
		"Normalization ignores unknown IDs and safely repairs malformed values on known records")


func _record(service: RefCounted, character: StringName, difficulty: StringName) -> Dictionary:
	return service.call("character_record", character, GROVE, difficulty)


func _stats(level: int, kills: int, seconds: float, clears: int) -> Dictionary:
	return {"highest_level": level, "enemies_defeated": kills, "survival_seconds": seconds, "clears": clears}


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
	print("Character records smoke: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
