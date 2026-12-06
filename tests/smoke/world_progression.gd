extends SceneTree

const Fixture := preload("res://tests/support/app_fixture.gd")
const Service := preload("res://core/persistence/progression_service.gd")
const Store := preload("res://core/persistence/save_store.gd")
const GROVE := &"whispering_grove"
const CAVES := &"crystal_caverns"
const NORMAL := &"normal"
const HARD := &"hard"
const BRAM := &"bram"
const LEGACY := "res://tests/fixtures/m5-profile-v1.json"

var _checks := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_unlocks()
	_check_legacy_records()
	print("World progression smoke: %d checks, %d failures" % [_checks, _failed])
	quit(int(_failed > 0))


func _check_unlocks() -> void:
	var service := Service.new(Fixture.isolated_path())
	var level := service.stage_definition(CAVES).level_definition
	var invalid_level = level.duplicate()
	invalid_level.boss_scene = null
	_check(level.is_playable() and not invalid_level.is_playable() and service.begin_run(&"missing_world", NORMAL).is_empty(),
		"Configured stages validate required scenes and reject unknown stages")
	_check(service.stage_definition(GROVE).level_definition.world_id == &"grove" and level.world_id == &"caverns",
		"Both level resources have stable and distinct world IDs")
	_check(level.survival_duration == 180.0 and level.wave_index_at(0.0) == 0 and level.wave_index_at(59.99) == 0
		and level.wave_index_at(60.0) == 1 and level.wave_index_at(120.0) == 2 and level.wave_index_at(180.0) == -1,
		"The authored Caverns waves cover each active interval up to the boss")
	_check(level.waves[0].max_active == 14 and level.waves[1].max_active == 22 and level.waves[2].max_active == 28,
		"The authored wave populations are capped")
	_check(service.begin_run(CAVES, NORMAL).is_empty() and service.begin_run(CAVES, HARD).is_empty(),
		"Direct start rejects both Caverns difficulties on a fresh save")
	_check(service.difficulty_lock_reason(CAVES, HARD) == "Clear Crystal Caverns on Normal.",
		"Caverns Hard describes its own progression prerequisite")
	var failed_run := service.begin_run(GROVE, NORMAL)
	var failed_receipt := service.settle(failed_run.run_id, false, 16, 4, 170.0)
	_check(failed_receipt.status == &"ok" and not service.can_start(CAVES, NORMAL), "Grove defeat leaves Caverns locked")
	var run := service.begin_run(GROVE, NORMAL)
	var receipt := service.settle(run.run_id, true, 16, 4, 180.0)
	_check(receipt.status == &"ok" and receipt.hard_unlocked and service.difficulty_unlocked(HARD, GROVE),
		"Grove Normal unlocks Grove Hard")
	_check(receipt.unlocked_stage_names == PackedStringArray(["Crystal Caverns"]) and service.can_start(CAVES, NORMAL),
		"The first qualifying victory unlocks Caverns Normal and issues one stage notification")
	_check(service.begin_run(CAVES, HARD).is_empty(), "The Grove clear cannot start Caverns Hard")
	var clear := service.begin_run(CAVES, NORMAL)
	var cave_receipt := service.settle(clear.run_id, true, 33, 7, 180.0, 6)
	_check(cave_receipt.hard_unlocked and cave_receipt.unlocked_stage_names.is_empty() and cave_receipt.chest_essence == 6,
		"Caverns Normal unlocks its own Hard and settles cached Essence")
	_check(service.can_start(CAVES, HARD) and service.record(GROVE, NORMAL).clears == 1
		and service.record(CAVES, NORMAL).clears == 1 and service.record(CAVES, HARD).is_empty(),
		"Global records remain independent by stage and difficulty")
	var balance := service.balance()
	_check(service.settle(clear.run_id, true, 33, 7, 180.0, 6).status == &"duplicate" and service.balance() == balance,
		"Replayed settlement grants no second stage reward")
	var hard := service.begin_run(CAVES, HARD)
	_check(hard.level_definition == level and hard.difficulty.id == HARD and hard.run_id > clear.run_id,
		"Hard reuses the same stage configuration with the selected difficulty")
	var hard_receipt := service.settle(hard.run_id, true, 40, 8, 180.0)
	_check(hard_receipt.status == &"ok" and not hard_receipt.hard_unlocked and hard_receipt.unlocked_stage_names.is_empty()
		and service.record(CAVES, HARD).clears == 1 and service.record(CAVES, NORMAL).clears == 1,
		"Caverns Hard settles its own clear without repeating unlocks")


func _check_legacy_records() -> void:
	var path := Fixture.isolated_path()
	var legacy := FileAccess.get_file_as_string(LEGACY)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_check(false, "An isolated legacy profile can be created")
		return
	file.store_string(legacy)
	file.close()
	var service := Service.new(path)
	_check(service.can_start(CAVES, NORMAL) and not service.can_start(CAVES, HARD),
		"A legacy Grove Normal clear unlocks Caverns immediately")
	_check(FileAccess.get_file_as_string(path) == legacy and service.balance() == 90
		and service.rank(&"heartwood_vitality") == 1, "Reading legacy progression preserves bytes, balance, and talents")
	_check(service.begin_run(CAVES, NORMAL, BRAM).is_empty(), "An unlocked stage still validates hero ownership")
	_check(service.purchase_character(BRAM, service.character_definition(BRAM).unlock_cost) == &"ok",
		"The migrated profile can unlock and run with Bram")
	var normal := service.begin_run(CAVES, NORMAL, BRAM)
	if normal.is_empty():
		_check(false, "Bram can begin a Caverns run")
		return
	var receipt := service.settle(normal.run_id, true, 35, 7, 180.0)
	var restored := Service.new(path)
	_check(receipt.status == &"ok" and restored.can_start(CAVES, HARD) and restored.balance() == service.balance(),
		"Caverns clear, access and reward persist on the next launch")
	_check(restored.character_record(BRAM, CAVES, NORMAL).clears == 1
		and restored.character_record(&"aster", CAVES, NORMAL).is_empty()
		and restored.record(GROVE, NORMAL).clears == 2 and Store.new(path).load_snapshot().schema_version == 2,
		"Migration keeps old global history and credits only the new run's hero")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failed += 1
		printerr(description)
