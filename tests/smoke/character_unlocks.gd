extends SceneTree

const ProgressionService := preload("res://core/persistence/progression_service.gd")
const SaveStore := preload("res://core/persistence/save_store.gd")
const ASTER := &"aster"
const BRAM := &"bram"
const LUMI := &"lumi"
const UNKNOWN := &"unrecognized_hero"

var _directory: String
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var marker := FileAccess.create_temp(FileAccess.WRITE, "mythbeast-unlocks", "tmp")
	if not _check(marker != null, "The engine can allocate an isolated character purchase path"):
		_finish()
		return
	_directory = marker.get_path_absolute() + ".fixtures"
	marker.close()
	if not _check(DirAccess.make_dir_absolute(_directory) == OK, "An isolated character purchase directory is available"):
		_finish()
		return
	var path := _directory.path_join("fresh.json")
	var service: RefCounted = ProgressionService.new(path)
	for method in [&"characters", &"character_definition", &"character_unlocked", &"purchase_character",
		&"selected_character_id", &"select_character"]:
		if not _check(service.has_method(method), "The progression service exposes %s" % method):
			_finish()
			return
	_check_roster_and_rejections(service, path)
	_check_atomic_purchase_and_select()
	_finish()


func _check_roster_and_rejections(service: RefCounted, path: String) -> void:
	var ids: Array[StringName] = []
	for definition: Resource in service.call("characters"):
		ids.append(StringName(definition.get("id")))
	var aster := service.call("character_definition", ASTER) as Resource
	var bram := service.call("character_definition", BRAM) as Resource
	var lumi := service.call("character_definition", LUMI) as Resource
	_check(ids.size() == 3 and ids.has(ASTER) and ids.has(BRAM) and ids.has(LUMI)
		and aster != null and bram != null and lumi != null, "The service resolves the three authored heroes")
	if aster != null and bram != null and lumi != null:
		_check(aster.get("unlock_cost") == 0 and bram.get("unlock_cost") == 75 and lumi.get("unlock_cost") == 100,
			"Unlock prices come from the authored roster")
	_check(service.call("character_definition", UNKNOWN) == null and not service.call("character_unlocked", UNKNOWN),
		"Unknown heroes are neither defined nor unlocked")
	_check(service.call("selected_character_id") == ASTER and service.call("character_unlocked", ASTER)
		and not service.call("character_unlocked", BRAM) and not service.call("character_unlocked", LUMI),
		"A fresh save selects only the free hero")
	var prior := FileAccess.get_file_as_string(path)
	_check(service.call("purchase_character", UNKNOWN, 75) == &"invalid"
		and service.call("select_character", UNKNOWN) == &"invalid", "Unknown IDs cannot be purchased or selected")
	_check(service.call("purchase_character", BRAM, 75) == &"unaffordable"
		and service.call("select_character", BRAM) == &"locked", "Locked heroes remain unavailable without the quoted currency")
	_check(service.call("select_character", ASTER) == &"ok" and service.call("balance") == 0
		and FileAccess.get_file_as_string(path) == prior, "Rejected and unchanged requests leave the committed profile alone")


func _check_atomic_purchase_and_select() -> void:
	var path := _directory.path_join("funded.json")
	var profile := SaveStore.default_snapshot()
	profile.profile.star_essence = 250
	profile.profile.permanent_upgrades = {"heartwood_vitality": 2, "arcane_focus": 1}
	if not _check(SaveStore.new(path).save_snapshot(profile), "A disposable funded profile is committed"):
		return
	var service: RefCounted = ProgressionService.new(path)
	var prior := FileAccess.get_file_as_string(path)
	_check(service.call("purchase_character", BRAM, 74) == &"stale"
		and FileAccess.get_file_as_string(path) == prior, "A stale quote neither unlocks nor charges")
	var blocked := path + ".tmp"
	if not _check(DirAccess.make_dir_absolute(blocked) == OK, "The character purchase staging write can be blocked"):
		return
	_check(service.call("purchase_character", BRAM, 75) == &"save_failed"
		and service.call("balance") == 250 and not service.call("character_unlocked", BRAM)
		and FileAccess.get_file_as_string(path) == prior, "A failed save publishes neither the debit nor the unlock")
	_check(DirAccess.remove_absolute(blocked) == OK, "The staged purchase can be retried")
	_check(service.call("purchase_character", BRAM, 75) == &"ok"
		and service.call("balance") == 175 and service.call("character_unlocked", BRAM)
		and service.call("selected_character_id") == ASTER,
		"A successful purchase unlocks Bram and debits exactly 75 in one save")
	var purchased := FileAccess.get_file_as_string(path)
	_check(service.call("purchase_character", BRAM, 75) == &"already_unlocked"
		and service.call("balance") == 175 and FileAccess.get_file_as_string(path) == purchased,
		"A second confirmation cannot charge the same character again")
	_check(service.call("rank", &"heartwood_vitality") == 2 and service.call("rank", &"arcane_focus") == 1,
		"A character purchase preserves existing upgrades")
	if _check(DirAccess.make_dir_absolute(blocked) == OK, "The selection save can be blocked independently"):
		_check(service.call("select_character", BRAM) == &"save_failed"
			and service.call("selected_character_id") == ASTER and FileAccess.get_file_as_string(path) == purchased,
			"A failed selection leaves the previous preference committed")
		DirAccess.remove_absolute(blocked)
	_check(service.call("select_character", BRAM) == &"ok" and service.call("selected_character_id") == BRAM
		and service.call("balance") == 175, "An unlocked character is selected without spending currency")
	var reopened: RefCounted = ProgressionService.new(path)
	_check(reopened.call("character_unlocked", BRAM) and reopened.call("selected_character_id") == BRAM
		and reopened.call("balance") == 175 and reopened.call("purchase_character", BRAM, 75) == &"already_unlocked",
		"Opening the committed save restores the selection and still rejects a duplicate charge")
	_check(reopened.call("purchase_character", LUMI, 100) == &"ok" and reopened.call("balance") == 75
		and reopened.call("character_unlocked", LUMI) and reopened.call("selected_character_id") == BRAM,
		"Lumi's configured 100 cost is distinct from Bram's cost")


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
	print("Character unlock fixture: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
