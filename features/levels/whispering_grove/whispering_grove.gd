extends Node2D

signal back_requested
signal restart_requested
signal stages_requested
signal elite_defeated(variant: EliteVariantDefinition, world_position: Vector2)

enum RunState { PLAYING, PAUSED, CHOOSING_UPGRADE, ENDED, CHOOSING_TREASURE, CHOOSING_EVENT }
enum TreasureSource { CHEST, CACHE, TRIAL }

const English = preload("res://data/localization/english.gd")
const ArenaCamera = preload("res://features/levels/arena_camera.gd")
const ArenaBorder = preload("res://features/levels/arena_border.gd")
const Silhouette = preload("res://features/combat/silhouette/combat_silhouette.gd")
const EvolutionDefinition = preload("res://data/definitions/evolution_definition.gd")
const BasicAttack = preload("res://features/combat/basic_attack.gd")
const BossActor = preload("res://features/bosses/boss_actor.gd")
const CharacterDefinition = preload("res://data/definitions/character_definition.gd")
const Player = preload("res://features/player/player.gd")
const EliteVariantDefinition = preload("res://data/definitions/elite_variant_definition.gd")
const EnemyActor = preload("res://features/enemies/enemy_actor.gd")
const EventDefinition = preload("res://data/definitions/event_definition.gd")
const EventDirector = preload("res://features/events/event_director.gd")
const EventPrompt = preload("res://ui/components/event_prompt.gd")
const WaveSpawner = preload("res://features/enemies/wave_spawner.gd")
const LevelDefinition = preload("res://data/definitions/level_definition.gd")
const DifficultyDefinition = preload("res://data/definitions/difficulty_definition.gd")
const RunTimeline = preload("res://features/levels/run_timeline.gd")
const HazardField = preload("res://features/levels/hazards/hazard_field.gd")
const Progression = preload("res://features/progression/progression.gd")
const XpGem = preload("res://features/progression/xp_gem.gd")
const TreasureChest = preload("res://features/progression/treasure_chest.gd")
const TreasureRewards = preload("res://features/progression/treasure_rewards.gd")
const TreasureRewardRules = preload("res://data/definitions/treasure_reward_rules.gd")
const UpgradePicker = preload("res://ui/screens/upgrade_picker.gd")
const FloatingStick = preload("res://ui/components/floating_stick.gd")
const GroveHud = preload("res://ui/hud/grove_hud.gd")
const RunRewards = preload("res://ui/components/run_rewards.gd")
const CombatFeedback = preload("res://features/presentation/combat_feedback.gd")
const DamageResult = preload("res://features/combat/damage_result.gd")
const Feedback = preload("res://features/presentation/feedback.gd")
const XP_GEM_SCENE = preload("res://features/progression/xp_gem.tscn")
const CHEST_SCENE = preload("res://features/progression/treasure_chest.tscn")
const EVENT_PROMPT = preload("res://ui/components/event_prompt.tscn")
const TRIAL_ICON = preload("res://assets/abilities/iron_guard.svg")
const LEAVE_ICON = preload("res://assets/abilities/swift_steps.svg")
const MAX_ACTIVE_GEMS := 48
const BOSS_ENTRY_FRACTIONS := [Vector2(0.50, 0.24), Vector2(0.24, 0.28), Vector2(0.76, 0.28),
	Vector2(0.27, 0.58), Vector2(0.73, 0.58), Vector2(0.50, 0.78)]

@export var definition: LevelDefinition
@export var upgrade_seed := 0
@export var event_seed := 0
@export var treasure_reward_rules: TreasureRewardRules = preload("res://data/progression/treasure_reward_rules.tres")

@onready var _player: Player = %Player
@onready var _spawner: WaveSpawner = %WaveSpawner
@onready var _timeline: RunTimeline = %RunTimeline
@onready var _progression: Progression = %Progression
@onready var _picker: UpgradePicker = %UpgradePicker
@onready var _treasure_picker: UpgradePicker = %TreasurePicker
@onready var _event_picker: UpgradePicker = %EventPicker
@onready var _rewards: Node2D = %Rewards
@onready var _chests: Node2D = %Chests
@onready var _hud: GroveHud = %HUD
@onready var _movement_area: Control = _hud.get_node("%MovementArea")
@onready var _feedback: CombatFeedback = %CombatFeedback
@onready var _camera: ArenaCamera = $World/Camera2D
@onready var _walls: ArenaBorder = $World/ArenaBounds
@onready var _stick: FloatingStick = %MovementStick
@onready var _pause_overlay: Control = %PauseOverlay
@onready var _pause_panel: Control = %PausePanel
@onready var _game_over_panel: Control = %GameOverPanel
@onready var _victory_panel: Control = %VictoryPanel
@onready var _pause_button: Button = _hud.get_node("%PauseButton")
@onready var _resume: Button = %Resume
@onready var _try_again: Button = %TryAgain

var _state := RunState.PLAYING
var _transition_requested := false
var _upgrade_random := RandomNumberGenerator.new()
var _event_reward_random := RandomNumberGenerator.new()
var _offered_ids: Array[StringName] = []
var _treasure_offer: Dictionary[StringName, Dictionary] = {}
var _pending_chests: Array[TreasureSource] = []
var _pending_event := 0
var _event_action_ticket := 0
var _events: EventDirector
var _event_prompt: EventPrompt
var _treasure_rewards: TreasureRewards
var _selection_scheduled := false
var _boss: BossActor
var _environment: Node2D
var _hazards: HazardField
var _field_bounds := Rect2()
var _placement_retry := 0.0
var _clock_second := -1
var run_id := 0
var _difficulty: DifficultyDefinition
var _treasure_essence_capacity := -1
var _settle: Callable
var _reward_panel: RunRewards
var _reward_saved := false
var _run_won := false
var _settlement_chest_essence := 0


func configure_run(setup: Dictionary, settle_run: Callable) -> bool:
	var character := setup.get("character_definition") as CharacterDefinition
	var player := get_node("%Player") as Player
	if not player.configure_run(character, int(setup.get("bonus_hp", 0)),
			float(setup.get("magic_multiplier", 1.0)), float(setup.get("speed_multiplier", 1.0))):
		return false
	_treasure_essence_capacity = int(setup.get("treasure_essence_capacity", -1))
	var authored_level := setup.get("level_definition") as LevelDefinition
	if authored_level != null:
		definition = authored_level
	run_id = int(setup["run_id"])
	_difficulty = setup.get("difficulty") as DifficultyDefinition
	_settle = settle_run
	return true


func music_mood() -> StringName:
	return definition.music_mood


func _ready() -> void:
	_feedback.camera = _camera
	_feedback.bind_hud(_hud, _player)
	_treasure_rewards = TreasureRewards.new(treasure_reward_rules, _treasure_essence_capacity)
	_spawner.difficulty = _difficulty
	_spawner.play_area = _movement_area
	%Player.position = definition.player_start
	if definition.environment_scene != null:
		var environment := definition.environment_scene.instantiate()
		%Environment.add_child(environment)
		_environment = environment as Node2D
	_sync_field_bounds()
	_camera.follow(_player, _movement_area)
	_hud.set_level_name(definition.display_name)
	_spawner.minimum_spawn_distance = definition.minimum_spawn_distance
	_spawner.spawned.connect(_track_enemy_reward)
	elite_defeated.connect(_drop_treasure)
	_spawner.configure_elites(definition.elite_encounters, definition.max_active_elites)
	_timeline.wave_changed.connect(_apply_wave)
	_timeline.boss_intro_started.connect(_begin_boss_intro)
	_timeline.begin(definition)
	_update_clock()
	var basic_attack := _player.get_node("BasicAttack") as BasicAttack
	basic_attack.projectile_parent = %Effects
	_player.abilities.projectile_parent = %Effects
	_player.health.changed.connect(_hud.set_health)
	_player.health.damage_resolved.connect(_on_player_hit)
	_player.health.healed.connect(_on_player_healed)
	_player.health.depleted.connect(_show_game_over)
	if not definition.hazards.is_empty():
		_hazards = HazardField.new()
		_hazards.name = "HazardField"
		$World.add_child(_hazards)
		_start_hazards.call_deferred()
	if definition.event_pool != null:
		_start_events()
	_hud.set_health(_player.health.current, _player.health.maximum)
	_progression.changed.connect(_hud.set_progress)
	_progression.upgrades_pending.connect(_schedule_selection)
	_hud.set_progress(_progression.current_xp, _progression.required_xp, _progression.level)
	_picker.selected.connect(_select_upgrade)
	_treasure_picker.selected.connect(_select_treasure)
	_event_picker.selected.connect(_select_event)
	if upgrade_seed == 0:
		_upgrade_random.randomize()
	else:
		_upgrade_random.seed = upgrade_seed
	_stick.touch_region = _movement_area
	_movement_area.resized.connect(_retain_chests)
	_movement_area.resized.connect(_update_hazard_bounds)
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	%PauseHeading.text = tr(English.PAUSED)
	_resume.text = tr(English.RESUME)
	%BackToMenu.text = tr(English.BACK_TO_MENU)
	%GameOverHeading.text = tr(English.GAME_OVER)
	%GameOverMessage.text = "%s\n%s" % [tr(definition.display_name), _result_run_details()]
	_try_again.text = tr(English.TRY_AGAIN)
	%MainMenu.text = tr(English.MAIN_MENU)
	%VictoryHeading.text = tr(English.VICTORY)
	%VictoryMessage.text = "%s\n%s" % [tr(English.CLEARED) % tr(definition.display_name), _result_run_details()]
	%PlayAgain.text = tr(English.PLAY_AGAIN)
	%VictoryMainMenu.text = tr(English.MAIN_MENU)
	%VictoryStages.text = tr(English.STAGES)
	%DefeatStages.text = tr(English.STAGES)
	_pause_button.pressed.connect(_set_paused.bind(true))
	_resume.pressed.connect(_set_paused.bind(false))
	%BackToMenu.pressed.connect(_request_menu)
	_try_again.pressed.connect(_request_restart)
	%MainMenu.pressed.connect(_request_menu)
	%PlayAgain.pressed.connect(_request_restart)
	%VictoryMainMenu.pressed.connect(_request_menu)
	%VictoryStages.pressed.connect(_request_stages)
	%DefeatStages.pressed.connect(_request_stages)
	%VictoryRewards.retry_requested.connect(_settle_rewards)
	%DefeatRewards.retry_requested.connect(_settle_rewards)


func _physics_process(delta: float) -> void:
	if get_tree().paused or _transition_requested:
		return
	var direction := _stick.direction
	if direction.is_zero_approx():
		direction = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	_player.move_direction = direction
	if not direction.is_zero_approx():
		_hud.dismiss_guide()
	_timeline.advance(delta)
	_update_clock()
	if _timeline.phase == RunTimeline.Phase.SURVIVAL:
		_spawner.advance_elites(_timeline.elapsed)
		if _events != null:
			_events.advance(delta, _timeline.elapsed)
	elif _timeline.phase == RunTimeline.Phase.BOSS_INTRO:
		_continue_boss_intro(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		_set_paused(not _pause_overlay.visible)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"interact") and _request_event():
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_feedback.set_backgrounded(true)
			_set_paused(true)
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			_feedback.set_backgrounded(false)
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_feedback.set_backgrounded(true)
			_clear_movement()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if _state == RunState.ENDED:
				_request_menu()
			else:
				_set_paused(not _pause_overlay.visible)


func _set_paused(value: bool) -> void:
	if value and _state == RunState.PLAYING:
		_state = RunState.PAUSED
		%RunLoadout.text = _loadout_summary()
		_pause_overlay.show()
		_set_world_paused(true, _resume)
	elif not value and _state == RunState.PAUSED:
		_state = RunState.PLAYING
		_pause_overlay.hide()
		_present_next_selection()


func _loadout_summary() -> String:
	var abilities := _player.abilities
	var lines := PackedStringArray([tr(English.SKILL_SLOTS) % [abilities.owned_count(), abilities.base_ability_capacity]])
	for ability in abilities.catalog:
		if ability != null and abilities.rank_of(ability.id) > 0:
			lines.append("%s  %d/%d" % [tr(ability.display_name), abilities.rank_of(ability.id), ability.max_rank])
	for evolution in abilities.evolution_catalog:
		if evolution != null and abilities.has_evolution(evolution.id):
			lines.append(tr(evolution.display_name))
	var effects := _player.event_effects
	if effects.swift_remaining > 0.0:
		lines.append("%s  %ds" % [tr(English.SWIFT_WINDS), ceili(effects.swift_remaining)])
	if effects.spirit_remaining > 0.0:
		lines.append("%s  %ds" % [tr(English.FRIENDLY_SPIRIT), ceili(effects.spirit_remaining)])
	return "\n".join(lines)


func _set_world_paused(value: bool, focus_target: Control = null) -> void:
	_feedback.set_suspended(value)
	if value:
		_clear_movement()
	_pause_button.disabled = value
	if _event_prompt != null:
		_event_prompt.button.disabled = value
	get_tree().paused = value
	if focus_target != null and not OS.has_feature("mobile"):
		focus_target.grab_focus()


func _show_game_over() -> void:
	if not _timeline.finish(false):
		return
	_finish_run(_game_over_panel, _try_again)


func _finish_run(panel: Control, focus: Button) -> void:
	_state = RunState.ENDED
	_stop_events()
	_player.stop_run()
	if is_instance_valid(_boss):
		_boss.stop_combat()
	if _hazards != null:
		_hazards.stop()
	_clear_projectiles()
	_offered_ids.clear()
	_treasure_offer.clear()
	_pending_chests.clear()
	_picker.dismiss()
	_treasure_picker.dismiss()
	_settlement_chest_essence = _treasure_rewards.pending_essence
	_treasure_rewards = null
	for chest in _chests.get_children():
		chest.queue_free()
	_spawner.stop()
	_spawner.clear_elites()
	_hud.hide_boss_warning()
	_update_clock()
	_pause_panel.hide()
	panel.show()
	_pause_overlay.show()
	_set_world_paused(true, focus)
	_run_won = panel == _victory_panel
	_player.play_result(_run_won)
	Feedback.sound(self, &"victory" if _run_won else &"game_over")
	if not _run_won:
		%DefeatKills.text = _result_value(English.ENEMIES_DEFEATED, str(_timeline.enemies_defeated))
		%DefeatLevel.text = _result_value(English.LEVEL_REACHED, str(_progression.level))
		%DefeatTime.text = _result_value(English.SURVIVAL_TIME, _result_time())
	_reward_panel = %VictoryRewards if _run_won else %DefeatRewards
	_settle_rewards()


func _settle_rewards() -> void:
	if _reward_saved or _state != RunState.ENDED or not _settle.is_valid():
		return
	var receipt: Dictionary = _settle.call(
		run_id, _run_won, _timeline.enemies_defeated, _progression.level, _timeline.elapsed, _settlement_chest_essence
	)
	var status: StringName = receipt.get("status", &"invalid")
	_reward_saved = status == &"ok" or status == &"duplicate"
	_reward_panel.show_receipt(receipt, _run_won)


func _result_value(label: String, amount: String) -> String:
	return tr(English.VALUE_FORMAT) % [tr(label), amount]


func _result_run_details() -> String:
	var hero := tr(_player.definition.display_name)
	return tr(English.RUN_HERO_DIFFICULTY) % [hero, tr(_difficulty.display_name)] if _difficulty != null else hero


func _result_time() -> String:
	return GroveHud.format_time(floori(_timeline.elapsed + RunTimeline.EPSILON))


func _apply_wave(index: int) -> void:
	if index < 0:
		_spawner.stop()
		return
	_spawner.use_wave(definition.waves[index])
	if not _spawner.is_spawning():
		_spawner.start(_player, %Entities, _spawn_bounds())
	_hud.set_wave(index, definition.waves.size())


func _update_clock() -> void:
	if _timeline.phase == RunTimeline.Phase.BOSS_FIGHT or _timeline.boss_elapsed > 0.0:
		var seconds := floori(_timeline.boss_elapsed + RunTimeline.EPSILON)
		if _clock_second != seconds:
			_clock_second = seconds
			_hud.set_boss_clock(seconds)
		return
	var next := floori(_timeline.elapsed + RunTimeline.EPSILON)
	if next == _clock_second:
		return
	_clock_second = next
	_hud.set_clock(next, ceili(definition.survival_duration))


func _begin_boss_intro() -> void:
	_stop_events()
	_spawner.stop()
	_spawner.clear_enemies()
	if _hazards != null:
		_hazards.stop()
	_player.abilities.clear_transient_effects()
	_clear_projectiles()


func _clear_projectiles() -> void:
	for effect in %Effects.get_children():
		effect.hide()
		effect.set_physics_process(false)
		effect.queue_free()


func _continue_boss_intro(delta: float) -> void:
	if not is_instance_valid(_boss):
		_placement_retry = move_toward(_placement_retry, 0.0, delta)
		if _placement_retry > 0.0:
			return
		var boss_node := definition.boss_scene.instantiate()
		var boss := boss_node as BossActor
		if boss == null:
			boss_node.free()
			push_error("The configured boss scene must use BossActor.")
			_show_game_over()
			return
		var location := _boss_spawn_position(boss)
		if not location.is_finite():
			_placement_retry = 0.4
			boss.free()
			return
		var entities: Node2D = %Entities
		boss.position = entities.to_local(location)
		boss.configure_arena(_spawn_bounds())
		if _difficulty != null:
			boss.configure_difficulty(_difficulty.boss_hp_multiplier, _difficulty.boss_damage_multiplier)
		entities.add_child(boss)
		_boss = boss
		_hud.show_boss_intro(_boss.definition.display_name)
		Feedback.sound(self, &"boss_intro")
		_timeline.mark_boss_visible()
	if not _timeline.begin_boss():
		return
	_hud.show_boss(_boss.definition.display_name, _boss.health.maximum, _boss.health_bar_tint)
	_boss.health.changed.connect(_hud.set_boss_health)
	_boss.health.damage_resolved.connect(_on_boss_hit)
	_boss.phase_changed.connect(_hud.set_boss_phase)
	_boss.presentation_cue.connect(_on_boss_cue)
	_boss.defeated.connect(_boss_defeated, CONNECT_ONE_SHOT)
	_boss.start(_player)


func _boss_spawn_position(boss: BossActor) -> Vector2:
	var radius := boss.spawn_radius
	var body := boss.get_node("Visual/Body") as Sprite2D
	var visual := body.get_parent() as Node2D
	var art := visual.transform * body.transform * body.get_rect()
	# Reserve the taller of the warning and combat banners before either is displayed.
	var area := _movement_area.get_global_rect().grow_individual(-8.0, -100.0, -8.0, -8.0)
	var visible := _camera.world_rect(area)
	var bounds := _spawn_bounds().grow(-(radius + 4.0)).intersection(
		Rect2(visible.position - art.position, visible.size - art.size))
	if not bounds.has_area():
		return Vector2.INF
	var hero := Silhouette.bounds(_player).grow(12.0)
	var space := get_world_2d().direct_space_state
	var footprint := CircleShape2D.new()
	footprint.radius = radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = footprint
	query.collision_mask = 3 # World and player. The ordinary wave has been cleared.
	var best := Vector2.INF
	var best_distance := -1.0
	for fraction: Vector2 in BOSS_ENTRY_FRACTIONS:
		var candidate := bounds.position + bounds.size * fraction
		query.transform = Transform2D(0.0, candidate)
		if hero.intersects(Rect2(candidate + art.position, art.size)) or not space.intersect_shape(query, 1).is_empty():
			continue
		var distance := candidate.distance_squared_to(_player.global_position)
		if distance >= 125.0 * 125.0:
			return candidate
		if distance > best_distance:
			best_distance = distance
			best = candidate
	return best


func _boss_defeated() -> void:
	# A player death in the same physics step wins the terminal-state arbitration.
	_complete_victory.call_deferred()


func _complete_victory() -> void:
	if not _player.health.is_alive() or not _timeline.finish(true):
		return
	_feedback.request_haptic(&"boss_defeat")
	%VictoryKills.text = _result_value(English.ENEMIES_DEFEATED, str(_timeline.enemies_defeated))
	%VictoryLevel.text = _result_value(English.LEVEL_REACHED, str(_progression.level))
	%VictoryTime.text = _result_value(English.SURVIVAL_TIME, _result_time())
	_finish_run(_victory_panel, %PlayAgain)


func _track_enemy_reward(enemy: EnemyActor) -> void:
	enemy.projectile_parent = %Effects
	enemy.health.damage_resolved.connect(_on_enemy_hit.bind(enemy))
	enemy.health.depleted.connect(_drop_xp.bind(enemy), CONNECT_ONE_SHOT)
	if enemy.elite != null:
		Feedback.sound(self, &"boss_phase")
		_feedback.sparkle(enemy.global_position)


func _on_player_hit(result: DamageResult) -> void:
	_feedback.resolved_hit(result, _player, true, null, false, _timeline.phase == RunTimeline.Phase.BOSS_FIGHT)
	if result.lethal:
		var cause := _damage_source(result.context)
		if not cause.is_empty():
			%GameOverMessage.text += "\n" + tr(English.FINAL_HIT) % cause


func _damage_source(context: Dictionary) -> String:
	var id := int(context.get("source_id", 0))
	var source := instance_from_id(id) if is_instance_id_valid(id) else null
	if source is EnemyActor:
		return tr(source.elite.display_name if source.elite != null else source.definition.display_name)
	if source is BossActor:
		return tr(source.definition.display_name)
	match context.get("category"):
		&"hazard": return tr(English.RESONANCE_CRYSTAL)
		&"projectile": return tr(English.CRYSTAL_SHARD)
	return ""


func _on_player_healed(amount: int) -> void:
	if _state != RunState.ENDED and not _transition_requested:
		_feedback.heal(_player, amount)


func _on_enemy_hit(result: DamageResult, enemy: EnemyActor) -> void:
	_feedback.resolved_hit(result, enemy, false, enemy.health, enemy.elite != null)


func _on_boss_hit(result: DamageResult) -> void:
	_feedback.resolved_hit(result, _boss, false)


func _on_boss_cue(cue: StringName) -> void:
	Feedback.sound(self, cue)
	if cue == &"boss_stomp" or cue == &"boss_phase":
		_feedback.impact(2.8 if cue == &"boss_stomp" else 1.7)


func _drop_xp(enemy: EnemyActor) -> void:
	if _timeline.phase != RunTimeline.Phase.SURVIVAL or _transition_requested or enemy.is_queued_for_deletion():
		return
	_timeline.record_enemy_defeat(enemy.elite != null)
	if enemy.elite != null and enemy.grants_elite_chest:
		elite_defeated.emit(enemy.elite, enemy.global_position)
	_feedback.sparkle(enemy.global_position, true)
	if enemy.elite != null:
		_feedback.request_haptic(&"elite_defeat")
		Feedback.sound(self, &"elite_death")
	else:
		Feedback.sound(self, &"enemy_death")
	var reward := enemy.xp_reward()
	if reward <= 0:
		return
	var position := _rewards.to_local(enemy.global_position)
	if _rewards.get_child_count() >= MAX_ACTIVE_GEMS:
		# Consolidate uncollected rewards to keep the arena's pickup count bounded.
		var nearest: XpGem
		var nearest_distance := INF
		for node in _rewards.get_children():
			if node.is_queued_for_deletion() or not node.is_in_group(&"xp_gems"):
				continue
			var other := node as XpGem
			var distance := other.position.distance_squared_to(position)
			if distance < nearest_distance:
				nearest_distance = distance
				nearest = other
		if nearest != null:
			nearest.xp_value += reward
			return
	var gem := XP_GEM_SCENE.instantiate() as XpGem
	gem.position = position
	gem.setup(_player, reward)
	gem.collected.connect(_collect_xp.bind(gem), CONNECT_ONE_SHOT)
	_rewards.add_child(gem)


func _collect_xp(amount: int, gem: XpGem) -> void:
	if _timeline.is_finished() or _transition_requested:
		return
	_feedback.sparkle(gem.global_position)
	Feedback.sound(self, &"xp_pickup")
	_progression.grant_xp(amount)


func _drop_treasure(variant: EliteVariantDefinition, world_position: Vector2) -> void:
	if not variant.drops_treasure or _timeline.is_finished() or _transition_requested:
		return
	var chest := CHEST_SCENE.instantiate() as TreasureChest
	var safe_bounds := _chest_drop_bounds()
	if safe_bounds.has_area():
		world_position = world_position.clamp(safe_bounds.position, safe_bounds.end)
	chest.position = _chests.to_local(world_position)
	chest.setup(_player, _player.health)
	chest.collected.connect(_collect_treasure.bind(chest), CONNECT_ONE_SHOT)
	_chests.add_child(chest)
	_feedback.sparkle(world_position)


func _collect_treasure(chest: TreasureChest) -> void:
	if _timeline.is_finished() or _transition_requested:
		return
	_feedback.sparkle(chest.global_position, true)
	Feedback.sound(self, &"purchase")
	_pending_chests.append(TreasureSource.CHEST)
	_schedule_selection()


func _schedule_selection() -> void:
	if _selection_scheduled or _state == RunState.PAUSED or _state == RunState.ENDED or _transition_requested:
		return
	# Pausing here would skip other pickups still due in the same physics step.
	_selection_scheduled = true
	_present_next_selection.call_deferred()


func _present_next_selection() -> void:
	_selection_scheduled = false
	if _state == RunState.PAUSED or _state == RunState.ENDED or _transition_requested:
		return
	if not _offered_ids.is_empty() or not _treasure_offer.is_empty() or _event_action_ticket != 0:
		return
	if _progression.pending_upgrades > 0 and _offer_next_upgrade():
		return
	if _offer_next_treasure() or _offer_event() or _offer_next_treasure():
		return
	_state = RunState.PLAYING
	_set_world_paused(false, _pause_button)


func _offer_next_treasure() -> bool:
	while not _pending_chests.is_empty():
		var source: TreasureSource = _pending_chests.front()
		var cards := _treasure_rewards.roll(_player, _upgrade_random if source == TreasureSource.CHEST else _event_reward_random)
		if cards.is_empty():
			_pending_chests.pop_front()
			continue
		for card in cards:
			_treasure_offer[card.id] = card
		var heading := English.TREASURE_HEADING
		if source == TreasureSource.CACHE:
			heading = English.CACHE_HEADING
		elif source == TreasureSource.TRIAL:
			heading = English.TRIAL_SUCCESS
		_treasure_picker.set_copy(heading, English.TREASURE_SUBTITLE)
		_present_picker(_treasure_picker, cards, RunState.CHOOSING_TREASURE)
		return true
	return false


func _offer_next_upgrade() -> bool:
	var choices := _player.abilities.roll_upgrade_choices(_upgrade_random)
	if choices.is_empty():
		while _progression.consume_upgrade():
			pass
		return false
	var cards: Array[Dictionary] = []
	for ability in choices:
		var evolution := ability as EvolutionDefinition
		var next_rank := _player.abilities.rank_of(ability.id) + 1
		_offered_ids.append(ability.id)
		cards.append({
			"id": ability.id,
			"name": tr(ability.display_name),
			"description": tr(ability.description),
			"rank": next_rank,
			"max_rank": ability.max_rank,
			"icon": ability.icon,
			"detail": tr(evolution.recipe_caption) if evolution != null else
				ability.describe_upgrade(next_rank) + _evolution_hint(ability.id, next_rank),
			"badge": tr(English.EVOLUTION_BADGE) if evolution != null else "",
		})
	_picker.set_copy(English.UPGRADE_HEADING, tr(English.CHOOSE_SKILL) % [
		_player.abilities.owned_count(), _player.abilities.base_ability_capacity])
	_present_picker(_picker, cards, RunState.CHOOSING_UPGRADE)
	Feedback.sound(self, &"level_up")
	return true


func _evolution_hint(id: StringName, next_rank: int) -> String:
	var abilities := _player.abilities
	for evolution in abilities.evolution_catalog:
		if evolution == null or not evolution.available or abilities.has_evolution(evolution.id) \
				or evolution.prerequisites.get(id, 0) != next_rank:
			continue
		for partner in evolution.prerequisites:
			if partner == id or abilities.rank_of(partner) >= evolution.prerequisites[partner]:
				continue
			var other := abilities.definition_for(partner)
			if other != null and abilities.can_upgrade(partner):
				return "\n" + tr(English.NEXT_RECIPE) % [tr(evolution.display_name),
					tr(other.display_name), evolution.prerequisites[partner]]
	return ""


func _present_picker(picker: UpgradePicker, cards: Array[Dictionary], state: RunState) -> void:
	_state = state
	if not get_tree().paused:
		_set_world_paused(true)
	picker.present(cards)


func _select_upgrade(id: StringName) -> void:
	if _state != RunState.CHOOSING_UPGRADE or not _offered_ids.has(id):
		return
	_offered_ids.clear()
	_picker.dismiss()
	var evolved := _player.abilities.apply_evolution(id)
	if evolved or _player.abilities.apply_upgrade(id):
		_progression.consume_upgrade()
		Feedback.sound(self, &"chain" if evolved else &"upgrade_pick")
		if evolved:
			_feedback.sparkle(_player.global_position, true)
	_schedule_selection()


func _select_treasure(id: StringName) -> void:
	if _state != RunState.CHOOSING_TREASURE or not _treasure_offer.has(id) or _pending_chests.is_empty():
		return
	var card := _treasure_offer[id]
	_treasure_offer.clear()
	_treasure_picker.dismiss()
	var source: TreasureSource = _pending_chests.pop_front()
	if _treasure_rewards.apply(_player, card):
		Feedback.sound(self, &"upgrade_pick")
		if id == TreasureRewards.HEALING_DEW or id == TreasureRewards.ARCANE_SURGE:
			_feedback.sparkle(_player.global_position)
	elif not _timeline.is_finished():
		_pending_chests.push_front(source)
	_schedule_selection()


func _start_events() -> void:
	if event_seed == 0:
		var seed_source := RandomNumberGenerator.new()
		seed_source.randomize()
		event_seed = seed_source.randi()
	_event_reward_random.seed = event_seed ^ 0x413cd1a9
	_event_prompt = EVENT_PROMPT.instantiate() as EventPrompt
	_movement_area.add_child(_event_prompt)
	_event_prompt.interaction_requested.connect(_request_event)
	_stick.excluded_touch_control = _event_prompt.button
	_events = EventDirector.new()
	_events.name = "EventDirector"
	$World.add_child(_events)
	_events.prompt_changed.connect(_event_prompt.offer)
	_events.notice.connect(_event_notice)
	_events.trial_time_changed.connect(_event_prompt.show_trial)
	_events.reward_earned.connect(_queue_event_reward)
	_events.start(definition, _player, _spawner, _hazards, _hazard_bounds, _reserved_event_spots, event_seed)


func _stop_events() -> void:
	if _events == null:
		return
	_events.stop()
	_event_prompt.clear()
	_pending_event = 0
	_event_action_ticket = 0
	_event_picker.dismiss()


func _reserved_event_spots() -> Array[Vector2]:
	var spots: Array[Vector2] = []
	var bounds := _spawn_bounds().grow(-40.0)
	for fraction: Vector2 in BOSS_ENTRY_FRACTIONS:
		spots.append(bounds.position + bounds.size * fraction)
	return spots


func _event_notice(message: String) -> void:
	_event_prompt.announce(message)
	if message == English.EVENT_DISCOVERY or message == English.TRIAL_SUCCESS:
		Feedback.sound(self, &"confirm")


func _queue_event_reward(kind: StringName) -> void:
	if _timeline.phase != RunTimeline.Phase.SURVIVAL or _transition_requested or not _player.health.is_alive():
		return
	_pending_chests.append(TreasureSource.CACHE if kind == EventDefinition.CACHE else TreasureSource.TRIAL)
	_schedule_selection()


func _request_event() -> bool:
	if _events == null or _state != RunState.PLAYING or _transition_requested or _timeline.phase != RunTimeline.Phase.SURVIVAL:
		return false
	var ticket := _events.reserve_interaction()
	if ticket == 0:
		return false
	_pending_event = ticket
	_clear_movement()
	_schedule_selection()
	return true


func _offer_event() -> bool:
	if _pending_event == 0:
		return false
	var ticket := _pending_event
	_pending_event = 0
	var kind := _events.kind_for_reservation(ticket)
	match kind:
		EventDefinition.SHRINE:
			var blessings := _player.event_effects.blessing_cards()
			if not blessings.is_empty():
				_event_action_ticket = ticket
				_event_picker.set_copy(English.SHRINE_HEADING, English.SHRINE_SUBTITLE)
				_present_picker(_event_picker, blessings, RunState.CHOOSING_EVENT)
				return true
		EventDefinition.ALTAR:
			var choices: Array[Dictionary] = [
				{"id": &"accept_trial", "name": English.TRIAL_ACCEPT, "icon": TRIAL_ICON,
					"description": English.TRIAL_ACCEPT_DETAIL},
				{"id": &"leave_trial", "name": English.TRIAL_LEAVE, "icon": LEAVE_ICON,
					"description": English.TRIAL_LEAVE_DETAIL},
			]
			_event_action_ticket = ticket
			_event_picker.set_copy(English.ALTAR_HEADING, English.ALTAR_SUBTITLE)
			_present_picker(_event_picker, choices, RunState.CHOOSING_EVENT)
			return true
		EventDefinition.CACHE:
			_events.complete_interaction(ticket)
		EventDefinition.SPIRIT:
			if _player.event_effects.grant_spirit() and _events.complete_interaction(ticket):
				_event_notice(English.SPIRIT_JOIN)
	_events.release_interaction(ticket)
	return false


func _select_event(id: StringName) -> void:
	if _state != RunState.CHOOSING_EVENT or _event_action_ticket == 0:
		return
	var ticket := _event_action_ticket
	_event_action_ticket = 0
	_event_picker.dismiss()
	var kind := _events.kind_for_reservation(ticket)
	if (kind == EventDefinition.ALTAR and id == &"accept_trial") \
		or (kind == EventDefinition.SHRINE and _player.event_effects.apply_blessing(id)):
		_events.complete_interaction(ticket)
	else:
		_events.release_interaction(ticket)
	_schedule_selection()


func _request_menu() -> void:
	if _transition_requested:
		return
	_transition_requested = true
	_stop_events()
	back_requested.emit()


func _request_restart() -> void:
	if _state != RunState.ENDED or _transition_requested:
		return
	_transition_requested = true
	restart_requested.emit()


func _request_stages() -> void:
	if _state != RunState.ENDED or _transition_requested:
		return
	_transition_requested = true
	stages_requested.emit()


func _spawn_bounds() -> Rect2:
	return _field_bounds


func _on_viewport_size_changed() -> void:
	_clear_movement()
	_sync_field_bounds.call_deferred()


func _sync_field_bounds() -> void:
	# Viewport expansion changes the field. Following the hero and screen shake never do.
	var view_size := get_viewport_rect().size / _camera.zoom
	var bounds := Rect2(-view_size * 0.5, view_size)
	if not bounds.has_area():
		bounds = definition.arena_bounds
	if bounds.is_equal_approx(_field_bounds):
		return

	var shrank := _field_bounds.has_area() and not bounds.encloses(_field_bounds)
	_field_bounds = bounds
	_walls.set_field(_walls.global_transform.affine_inverse() * bounds, definition.world_id == &"caverns")
	_spawner.set_spawn_bounds(bounds)
	if is_instance_valid(_boss):
		_boss.configure_arena(bounds)
	if _environment != null and _environment.has_method(&"cover_view"):
		_environment.call(&"cover_view", bounds)
	if shrank:
		_retain_field_contents(bounds)
	_camera.refresh()
	_update_hazard_bounds()


func _start_hazards() -> void:
	if _timeline.phase == RunTimeline.Phase.SURVIVAL:
		_hazards.start(_player, definition.hazards, _hazard_bounds(), upgrade_seed)


func _update_hazard_bounds() -> void:
	if _hazards != null and _timeline.phase == RunTimeline.Phase.SURVIVAL:
		_hazards.set_safe_bounds(_hazard_bounds())


func _hazard_bounds() -> Rect2:
	var area := _movement_area.get_global_rect()
	return _field_bounds.intersection(Rect2(_field_bounds.position + area.position / _camera.zoom,
		area.size / _camera.zoom))


func _retain_field_contents(bounds: Rect2) -> void:
	for actor in %Entities.get_children():
		var collider_path := ^"Footprint" if actor == _boss else ^"GroundCollision"
		var collider := actor.get_node_or_null(collider_path) as CollisionShape2D
		if collider != null and collider.shape is CircleShape2D:
			var inside := bounds.grow(-collider.shape.radius - 0.25)
			actor.global_position = actor.global_position.clamp(inside.position, inside.end)

	var pickup_bounds := bounds.grow(-1.0)
	for gem in %Rewards.get_children():
		gem.global_position = gem.global_position.clamp(pickup_bounds.position, pickup_bounds.end)
	_retain_chests()
	for effect in %Effects.get_children():
		if not bounds.has_point(effect.global_position):
			effect.queue_free()


func _chest_drop_bounds() -> Rect2:
	var bounds := _field_bounds.grow(-TreasureChest.FOOTPRINT)
	var play_area := _movement_area.get_global_rect()
	if not play_area.has_area():
		return bounds
	var visible := _camera.world_rect(play_area).grow_individual(-TreasureChest.FOOTPRINT,
		-TreasureChest.TOP_CLEARANCE, -TreasureChest.FOOTPRINT, -TreasureChest.FOOTPRINT)
	var safe := bounds.intersection(visible)
	return safe if safe.has_area() else bounds


func _retain_chests() -> void:
	var bounds := _chest_drop_bounds()
	if bounds.has_area():
		for chest: TreasureChest in _chests.get_children():
			chest.global_position = chest.global_position.clamp(bounds.position, bounds.end)


func _clear_movement() -> void:
	_stick.cancel()
	_player.move_direction = Vector2.ZERO
