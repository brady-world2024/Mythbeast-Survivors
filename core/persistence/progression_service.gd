extends RefCounted
## Owns the validated profile and publishes changes only after a successful save.

const English = preload("res://data/localization/english.gd")
const SaveStore = preload("res://core/persistence/save_store.gd")
const CharacterRoster = preload("res://data/character_roster.gd")
const CharacterDefinition = preload("res://data/definitions/character_definition.gd")
const StageDefinition = preload("res://data/definitions/stage_definition.gd")
const DifficultyDefinition = preload("res://data/definitions/difficulty_definition.gd")
const UpgradeDefinition = preload("res://data/definitions/permanent_upgrade_definition.gd")

const GROVE = preload("res://data/progression/whispering_grove.tres")
const CAVERNS = preload("res://data/progression/crystal_caverns.tres")
const NORMAL = preload("res://data/progression/normal.tres")
const HARD = preload("res://data/progression/hard.tres")
const VITALITY = preload("res://data/progression/heartwood_vitality.tres")
const FOCUS = preload("res://data/progression/arcane_focus.tres")
const BOOTS = preload("res://data/progression/windstep_boots.tres")
const REWARDS = preload("res://data/progression/star_essence_rewards.tres")

const MAX_ENEMIES := 1_000_000
const MAX_LEVEL := 100
const MAX_ACTIVE_SECONDS := 86_400.0

var _store: SaveStore
var _character_roster := CharacterRoster.new()
var _snapshot: Dictionary
var _last_issued_run := 0
var _active_run_id := 0
var _active_character_id: StringName
var _active_stage: StageDefinition
var _active_difficulty: DifficultyDefinition
var _pending_outcome: Dictionary = {}

var load_status: StringName:
	get:
		return _store.load_status


func _init(path: String = "user://savegame.json") -> void:
	var caps: Dictionary = {}
	var stage_ids: Array[String] = []
	var difficulty_ids: Array[String] = []
	for upgrade in upgrades():
		caps[String(upgrade.id)] = upgrade.rank_limit()
	for stage in stages():
		stage_ids.append(String(stage.id))
	for difficulty in difficulties():
		difficulty_ids.append(String(difficulty.id))
	_store = SaveStore.new(path, caps, stage_ids, difficulty_ids)
	_snapshot = _store.load_snapshot()
	_last_issued_run = _last_settled_run()


func balance() -> int:
	return int(_snapshot.profile.star_essence)


func rank(id: StringName) -> int:
	return int(_snapshot.profile.permanent_upgrades.get(String(id), 0))


func characters() -> Array[CharacterDefinition]:
	return _character_roster.characters()


func character_definition(id: StringName) -> CharacterDefinition:
	return _character_roster.find(id)


func unlocked_character_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	var progress: Dictionary = _snapshot.get("character_progress", {})
	for id: String in progress.get("unlocked_characters", [String(CharacterRoster.DEFAULT_ID)]):
		result.append(StringName(id))
	return result


func character_unlocked(id: StringName) -> bool:
	return character_definition(id) != null and unlocked_character_ids().has(id)


func selected_character_id() -> StringName:
	var progress: Dictionary = _snapshot.get("character_progress", {})
	return StringName(progress.get("last_selected_character", CharacterRoster.DEFAULT_ID))


func purchase_character(id: StringName, quoted_cost: int) -> StringName:
	var character := character_definition(id)
	if character == null or quoted_cost < 0:
		return &"invalid"
	if character_unlocked(id):
		return &"already_unlocked"
	if quoted_cost != character.unlock_cost:
		return &"stale"
	if quoted_cost > balance():
		return &"unaffordable"
	if not _snapshot.has("character_progress"):
		return &"save_failed"

	var next := _snapshot.duplicate(true)
	next.profile.star_essence = balance() - quoted_cost
	next.character_progress.unlocked_characters.append(String(id))
	return &"ok" if _save(next) else &"save_failed"


func select_character(id: StringName) -> StringName:
	if character_definition(id) == null:
		return &"invalid"
	if not character_unlocked(id):
		return &"locked"
	if id == selected_character_id():
		return &"ok"
	if not _snapshot.has("character_progress"):
		return &"save_failed"

	var next := _snapshot.duplicate(true)
	next.character_progress.last_selected_character = String(id)
	return &"ok" if _save(next) else &"save_failed"


func upgrades() -> Array[UpgradeDefinition]:
	return [VITALITY, FOCUS, BOOTS]


func stages() -> Array[StageDefinition]:
	return [GROVE, CAVERNS]


func difficulties() -> Array[DifficultyDefinition]:
	return [NORMAL, HARD]


func stage_definition(id: StringName) -> StageDefinition:
	for definition in stages():
		if definition.id == id:
			return definition
	return null


func difficulty_definition(id: StringName) -> DifficultyDefinition:
	for definition in difficulties():
		if definition.id == id:
			return definition
	return null


func upgrade_definition(id: StringName) -> UpgradeDefinition:
	for definition in upgrades():
		if definition.id == id:
			return definition
	return null


func record(stage_id: StringName, difficulty_id: StringName) -> Dictionary:
	return _record_for(_snapshot.profile.best_records, stage_id, difficulty_id)


func character_record(character_id: StringName, stage_id: StringName, difficulty_id: StringName) -> Dictionary:
	var records: Dictionary = _snapshot.character_progress.records.get(String(character_id), {})
	return _record_for(records, stage_id, difficulty_id)


func _record_for(records: Dictionary, stage_id: StringName, difficulty_id: StringName) -> Dictionary:
	var stage_records: Dictionary = records.get(String(stage_id), {})
	var entry: Dictionary = stage_records.get(String(difficulty_id), {})
	return entry.duplicate()


func stage_unlocked(stage_id: StringName) -> bool:
	var stage := stage_definition(stage_id)
	return stage != null and _requirements_met(stage.requires_stage, stage.requires_difficulty)


func difficulty_unlocked(difficulty_id: StringName, stage_id: StringName = GROVE.id) -> bool:
	var stage := stage_definition(stage_id)
	if stage == null or difficulty_definition(difficulty_id) == null or not stage_unlocked(stage_id):
		return false
	var prerequisite: StringName = stage.difficulty_requirements.get(difficulty_id, &"")
	return prerequisite.is_empty() or _requirements_met(stage_id, prerequisite)


func difficulty_lock_reason(stage_id: StringName, difficulty_id: StringName) -> String:
	var stage := stage_definition(stage_id)
	if stage == null:
		return ""
	var prerequisite := difficulty_definition(stage.difficulty_requirements.get(difficulty_id, &""))
	if prerequisite == null:
		return ""
	return tr(English.CLEAR_STAGE_REQUIREMENT) % [tr(stage.display_name), tr(prerequisite.display_name)]


func _eligible_stage_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for stage in stages():
		if stage.available and stage_unlocked(stage.id):
			ids.append(stage.id)
	return ids


func can_start(stage_id: StringName, difficulty_id: StringName) -> bool:
	var stage := stage_definition(stage_id)
	if stage == null or not stage.available or stage.level_definition == null \
		or stage.level_definition.id != stage_id or not stage.level_definition.is_playable() \
		or not difficulty_unlocked(difficulty_id, stage_id):
		return false
	var scene := stage.scene
	return scene != null and scene.can_instantiate()


func begin_run(stage_id: StringName, difficulty_id: StringName, character_id: StringName = &"") -> Dictionary:
	if character_id.is_empty():
		character_id = selected_character_id()
	var character := character_definition(character_id)
	if character == null or not character_unlocked(character_id) \
			or _last_issued_run >= SaveStore.MAX_RUN_ID or not can_start(stage_id, difficulty_id):
		return {}
	_last_issued_run += 1
	_active_run_id = _last_issued_run
	_active_character_id = character_id
	_active_stage = stage_definition(stage_id)
	_active_difficulty = difficulty_definition(difficulty_id)
	_pending_outcome.clear()

	var bonuses := _permanent_bonuses()
	return {
		&"character_id": character_id,
		&"character_definition": character,
		&"stage_id": stage_id,
		&"difficulty_id": difficulty_id,
		&"scene": _active_stage.scene,
		&"level_definition": _active_stage.level_definition,
		&"difficulty": _active_difficulty,
		&"run_id": _active_run_id,
		&"bonus_hp": bonuses.maximum_health,
		&"magic_multiplier": 1.0 + bonuses.magic_damage * 0.01,
		&"speed_multiplier": 1.0 + bonuses.movement_speed * 0.01,
		&"treasure_essence_capacity": SaveStore.MAX_CURRENCY - balance(),
	}


func settle(
	run_id: int, victory: bool, kills: int, level: int, active_seconds: float, pending_chest_essence: int = 0
) -> Dictionary:
	if run_id <= 0:
		return _result(&"invalid")
	if run_id <= _last_settled_run():
		return _result(&"duplicate")
	if run_id != _active_run_id or not _valid_outcome(victory, kills, level, active_seconds) \
		or pending_chest_essence < 0 or pending_chest_essence > SaveStore.MAX_CURRENCY:
		return _result(&"invalid")

	var outcome := {
		"victory": victory, "kills": kills, "level": level,
		"seconds": active_seconds, "chest_essence": pending_chest_essence,
	}
	if not _pending_outcome.is_empty() and _pending_outcome != outcome:
		return _result(&"invalid")
	_pending_outcome = outcome

	var stage_id := _active_stage.id
	var hard_was_unlocked := difficulty_unlocked(HARD.id, stage_id)
	var stages_before := _eligible_stage_ids()
	var next := _snapshot.duplicate(true)
	var prior := balance()
	var reward: int = REWARDS.calculate(victory, kills, active_seconds, _active_difficulty.reward_multiplier)
	var chest_earned := mini(pending_chest_essence, SaveStore.MAX_CURRENCY - prior)
	var base_earned := clampi(reward, 0, SaveStore.MAX_CURRENCY - prior - chest_earned)
	next.profile.star_essence = prior + base_earned + chest_earned
	next.settlement.last_run_id = run_id
	_update_record(next.profile.best_records, victory, kills, level, active_seconds)
	var character_records: Dictionary = next.character_progress.records
	var character_key := String(_active_character_id)
	var personal: Dictionary = character_records.get(character_key, {})
	_update_record(personal, victory, kills, level, active_seconds)
	character_records[character_key] = personal
	if not _save(next):
		return _result(&"save_failed")

	_pending_outcome.clear()
	_active_run_id = 0
	_active_character_id = &""
	_active_stage = null
	_active_difficulty = null
	var receipt := _result(&"ok", balance() - prior, not hard_was_unlocked and difficulty_unlocked(HARD.id, stage_id))
	var newly_unlocked := PackedStringArray()
	for id in _eligible_stage_ids():
		if not stages_before.has(id):
			newly_unlocked.append(stage_definition(id).display_name)
	receipt["unlocked_stage_names"] = newly_unlocked
	receipt["chest_essence"] = chest_earned
	return receipt


func purchase(id: StringName, requested_rank: int) -> StringName:
	var definition := upgrade_definition(id)
	if definition == null:
		return &"invalid"

	var current := rank(id)
	if current >= definition.rank_limit():
		return &"max_rank"
	if requested_rank != current + 1:
		return &"stale"

	var cost := definition.cost_for(requested_rank)
	if cost <= 0:
		return &"invalid"
	if cost > balance():
		return &"unaffordable"

	var next := _snapshot.duplicate(true)
	next.profile.star_essence = balance() - cost
	next.profile.permanent_upgrades[String(id)] = requested_rank
	if not _save(next):
		return &"save_failed"
	return &"ok"


func audio_settings() -> Dictionary:
	return _snapshot.settings.duplicate(true)


func feedback_settings() -> Dictionary:
	return SaveStore.FeedbackPreferences.normalize(_snapshot.settings.get("feedback"))


func set_audio(music: float, sfx: float) -> bool:
	return set_settings(music, sfx, _snapshot.settings.reduced_effects)


func set_settings(music: float, sfx: float, reduced_effects: bool, feedback: Dictionary = {}) -> bool:
	if not is_finite(music) or not is_finite(sfx) or music < 0.0 or music > 1.0 or sfx < 0.0 or sfx > 1.0:
		return false
	var previous_feedback := feedback_settings()
	var next_feedback := SaveStore.FeedbackPreferences.normalize(previous_feedback.merged(feedback, true))
	if is_equal_approx(float(_snapshot.settings.music_volume), music) \
		and is_equal_approx(float(_snapshot.settings.sfx_volume), sfx) \
		and _snapshot.settings.reduced_effects == reduced_effects and previous_feedback == next_feedback:
		return true

	var next := _snapshot.duplicate(true)
	next.settings.music_volume = music
	next.settings.sfx_volume = sfx
	next.settings.reduced_effects = reduced_effects
	if next_feedback == SaveStore.FeedbackPreferences.DEFAULTS:
		next.settings.erase("feedback")
	else:
		next.settings["feedback"] = next_feedback
	return _save(next)


func _requirements_met(stage_id: StringName, difficulty_id: StringName) -> bool:
	if stage_id.is_empty() and difficulty_id.is_empty():
		return true
	return int(record(stage_id, difficulty_id).get("clears", 0)) > 0


func _permanent_bonuses() -> Dictionary:
	var values := {"maximum_health": 0, "magic_damage": 0, "movement_speed": 0}
	for definition in upgrades():
		values[definition.effect] += definition.bonus_for(rank(definition.id))
	return values


func _valid_outcome(victory: bool, kills: int, level: int, active_seconds: float) -> bool:
	if _active_character_id.is_empty() or _active_stage == null or _active_difficulty == null:
		return false
	if kills < 0 or kills > MAX_ENEMIES or level < 1 or level > MAX_LEVEL \
		or not is_finite(active_seconds) or active_seconds < 0.0 or active_seconds > MAX_ACTIVE_SECONDS:
		return false
	return not victory or active_seconds >= _active_stage.target_survival_seconds


func _update_record(records: Dictionary, victory: bool, kills: int, level: int, seconds: float) -> void:
	var stage_id := String(_active_stage.id)
	var difficulty_id := String(_active_difficulty.id)
	var stage_records: Dictionary = records.get(stage_id, {})
	var prior: Dictionary = stage_records.get(difficulty_id, {})
	stage_records[difficulty_id] = {
		"highest_level": maxi(int(prior.get("highest_level", 1)), level),
		"enemies_defeated": maxi(int(prior.get("enemies_defeated", 0)), kills),
		"survival_seconds": maxf(float(prior.get("survival_seconds", 0.0)), minf(seconds, _active_stage.target_survival_seconds)),
		"clears": mini(SaveStore.MAX_RUN_ID, int(prior.get("clears", 0)) + int(victory)),
	}
	records[stage_id] = stage_records


func _last_settled_run() -> int:
	return int(_snapshot.settlement.last_run_id)


func _result(status: StringName, earned: int = 0, hard_unlocked: bool = false) -> Dictionary:
	return {"status": status, "earned": earned, "total": balance(), "hard_unlocked": hard_unlocked}


func _save(next: Dictionary) -> bool:
	if not _store.save_snapshot(next):
		return false
	_snapshot = next
	return true
