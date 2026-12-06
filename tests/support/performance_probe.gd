extends SceneTree
## Render-load fixture. Run menu, switch, -1 (idle), an actor count, or 0 (boss).
## Options include basic, elite, advanced, phase1, reduced, hero=<id>, signature,
## and caverns with mites, mixed, or pulses to select the composition and effects.

const Roster := preload("res://data/character_roster.gd")
const AppFixture := preload("res://tests/support/app_fixture.gd")
const Arena := preload("res://features/levels/whispering_grove/whispering_grove.tscn")
const Caverns := preload("res://features/levels/crystal_caverns/crystal_caverns.tscn")
const Store := preload("res://core/persistence/save_store.gd")
const Hazard := preload("res://features/levels/hazards/timed_hazard.gd")
const Guardian := preload("res://features/bosses/prismheart_guardian.gd")
const Player = preload("res://features/player/player.gd")
const Actor = preload("res://features/enemies/enemy_actor.gd")
const Timeline = preload("res://features/levels/run_timeline.gd")
const Projectile = preload("res://features/combat/arcane_bolt.gd")
const Comfort = preload("res://features/presentation/comfort.gd")
const EMERALD := preload("res://data/elites/emerald_slime.tres")
const PRISMATIC := preload("res://data/elites/prismatic_sentinel.tres")
const BOLT := preload("res://features/combat/arcane_bolt.tscn")
const SCENES: Array[PackedScene] = [
	preload("res://features/enemies/forest_slime.tscn"),
	preload("res://features/enemies/swift_fangling.tscn"),
	preload("res://features/enemies/moss_golem.tscn"),
]
const CAVERN_SCENES: Array[PackedScene] = [
	preload("res://features/enemies/crystal_mite.tscn"),
	preload("res://features/enemies/glimmer_bat.tscn"),
	preload("res://features/enemies/geode_sentinel.tscn"),
]
const CAVERN_POSITIONS: Array[Vector2] = [
	Vector2(-155, -219), Vector2(-95, -225), Vector2(-35, -240), Vector2(36, -232), Vector2(102, -223), Vector2(165, -227),
	Vector2(-161, -41), Vector2(-92, -47), Vector2(-35, -117), Vector2(32, -115), Vector2(97, -108), Vector2(171, -118),
	Vector2(-168, 37), Vector2(-109, 43), Vector2(-89, 109), Vector2(76, 45), Vector2(111, 72), Vector2(177, 55),
	Vector2(-168, 186), Vector2(-109, 194), Vector2(-35, 178), Vector2(32, 176), Vector2(70, 201), Vector2(180, 120),
	Vector2(-177, 302), Vector2(-100, 299), Vector2(-35, 288), Vector2(37, 282),
]
const SWITCH_HEROES := [&"aster", &"bram", &"lumi"]
const SWITCH_STAGES := [&"whispering_grove", &"crystal_caverns"]
const SAMPLE_TICKS := 180

var _app: Node
var _arena: Node2D
var _player: Player
var _effects: Node2D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var argument := OS.get_cmdline_user_args()
	if argument.is_empty():
		quit(2)
		return
	var scenario := argument[0]
	var switching := scenario == "switch"
	var count := -2 if scenario == "menu" or switching else int(scenario)
	var caverns := argument.has("caverns")
	var boss_phase := 1 if argument.has("phase1") else 2
	if scenario == "menu" or switching:
		var path := AppFixture.isolated_path()
		if switching and not _prepare_switch_profile(path):
			quit(2)
			return
		_app = AppFixture.instantiate(path)
		if _app == null:
			push_error("The application scene could not be loaded.")
			quit(2)
			return
		root.add_child(_app)
	else:
		Comfort.reduced_effects = argument.has("reduced")
		if not await _prepare_arena(count, boss_phase, argument):
			quit(2)
			return
	var sample: Array[float] = []
	var draw_peak := 0
	var physics_peak := 0.0
	var process_peak := 0.0
	var peak_nodes := 0
	var peak_projectiles := 0
	var peak_enemy_projectiles := 0
	var peak_hazard_pulses := 0
	var peak_texture_memory := 0.0
	var boss_patterns: Array[int] = []
	var completed_switches := 0
	var talent_observed := false
	var active_min := 1000
	var active_max := 0
	for frame in range(75 if argument.has("signature") else 45):
		await physics_frame
	var boss: Node = _arena.get("_boss") if count == 0 else null
	if count == 0 and not _is_boss_phase(boss, boss_phase):
		return
	var ticks := 540 if caverns and count == 0 else SAMPLE_TICKS
	for frame in range(ticks):
		var start := Time.get_ticks_usec()
		if switching and frame % 30 == 0:
			var stage: StringName = SWITCH_STAGES[completed_switches % SWITCH_STAGES.size()]
			var hero: StringName = SWITCH_HEROES[completed_switches / 2]
			if not bool(_app.call("_start_run", stage, &"normal", hero)):
				push_error("Could not switch to %s with %s." % [stage, hero])
				quit(2)
				return
			completed_switches += 1
		if argument.has("signature") and frame % 120 == 0 and _player.definition.id == &"bram":
			_player.receive_damage(14)
		if count > 0 and not caverns and not argument.has("basic") and not argument.has("signature") and frame % 30 == 0:
			_emit_projectile_burst()
		if count >= 0:
			_cycle_movement(frame)
		await process_frame
		sample.append(float(Time.get_ticks_usec() - start) * 0.001)
		if argument.has("signature") and not talent_observed:
			talent_observed = _talent_presented()
		var actors := get_nodes_in_group(&"combat_enemies").size()
		var hostile_shots := get_nodes_in_group(&"enemy_projectiles").size()
		var projectiles := get_nodes_in_group(&"arcane_bolts").size() + get_nodes_in_group(&"thorn_projectiles").size() + hostile_shots
		peak_enemy_projectiles = maxi(peak_enemy_projectiles, hostile_shots)
		if caverns and _arena != null:
			var pulses := 0
			for hazard: Hazard in _arena.get_node("World/HazardField").get_children():
				pulses += int(hazard.occupies_pulse_slot())
			peak_hazard_pulses = maxi(peak_hazard_pulses, pulses)
		if boss is Guardian and not boss_patterns.has(boss.attack_state):
			boss_patterns.append(boss.attack_state)
		active_min = mini(active_min, actors)
		active_max = maxi(active_max, actors)
		peak_projectiles = maxi(peak_projectiles, projectiles)
		peak_nodes = maxi(peak_nodes, get_node_count())
		draw_peak = maxi(draw_peak, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		physics_peak = maxf(physics_peak, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		process_peak = maxf(process_peak, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		peak_texture_memory = maxf(peak_texture_memory, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0)
	if count == 0 and not _is_boss_phase(boss, boss_phase):
		return
	sample.sort()
	print("Profile scenario=", scenario, " boss_phase=", boss_phase if count == 0 else 0,
		" hero=", _player.definition.id if _player != null else &"", " options=", argument.slice(1), " reduced_effects=", Comfort.reduced_effects, " active_min=", active_min, " active_max=", active_max,
		" talent_observed=", talent_observed, " samples=", ticks, " measured_fps=", 1000.0 * ticks / sample.reduce(func(sum: float, value: float) -> float: return sum + value, 0.0), " median_ms=", sample[floori(ticks * 0.5)],
		" p95_ms=", sample[floori(float(ticks) * 0.95)], " max_ms=", sample.back(),
		" peak_nodes=", peak_nodes, " peak_projectiles=", peak_projectiles,
		" draw_peak=", draw_peak, " physics_peak_ms=", physics_peak, " process_peak_ms=", process_peak,
		" hostile_shots=", peak_enemy_projectiles, " hazard_pulses=", peak_hazard_pulses,
		" boss_patterns=", boss_patterns, " stage_switches=", completed_switches, " peak_texture_mib=", peak_texture_memory,
		" static_memory_mb=", Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
	for action in [&"move_right", &"move_down", &"move_left", &"move_up"]:
		Input.action_release(action)
	if _app != null:
		_app.call("request_quit")
	else:
		quit(0)


func _prepare_arena(count: int, boss_phase: int, options: PackedStringArray) -> bool:
	var caverns := options.has("caverns")
	_arena = (Caverns if caverns else Arena).instantiate() as Node2D
	var hero_id := Roster.DEFAULT_ID
	for option in options:
		if option.begins_with("hero="):
			hero_id = StringName(option.trim_prefix("hero="))
	var hero := Roster.new().find(hero_id)
	_player = _arena.get_node("%Player") as Player
	if not _player.configure_run(hero):
		_arena.free()
		push_error("Unknown or invalid hero for performance scenario: %s" % hero_id)
		return false
	root.add_child(_arena)
	_arena.get_node("%WaveSpawner").stop()
	_effects = _arena.get_node("%Effects") as Node2D
	_player.health.configure(2000)
	_prepare_build(count, options)
	if options.has("pulses") and caverns:
		await physics_frame
		await physics_frame
		for hazard: Hazard in _arena.get_node("World/HazardField").get_children():
			hazard.set("_remaining", 1.1)
	if count > 0:
		_build_enemy_mix(count, options)
		if options.has("elite") and caverns:
			_arena.call("_drop_treasure", PRISMATIC, Vector2(145.0, 150.0))
	elif count == 0:
		var timeline := _arena.get_node("%RunTimeline") as Timeline
		timeline.advance(180.0)
		for frame in range(160):
			await physics_frame
		if timeline.phase != Timeline.Phase.BOSS_FIGHT:
			push_error("Boss did not enter the fight.")
			return false
		var boss := _arena.get("_boss") as Node2D
		if caverns:
			boss.global_position = Vector2(-103.0, 33.0)
			_player.global_position = Vector2(40.0, 33.0)
		if options.has("signature"):
			_player.position = boss.position + Vector2(75, 40)
		if boss_phase == 2:
			var health := boss.get_node("Health")
			var phase_two_health := floori(float(health.get("maximum")) / 2.0)
			var damage := int(health.get("current")) - phase_two_health
			if damage > 0:
				health.call("damage", damage)
	return true


func _prepare_switch_profile(path: String) -> bool:
	var profile := Store.default_snapshot()
	profile.profile.best_records = {"whispering_grove": {"normal": {
		"clears": 1, "enemies_defeated": 20, "highest_level": 6, "survival_seconds": 180.0,
	}}}
	profile.character_progress.unlocked_characters = ["aster", "bram", "lumi"]
	return Store.new(path).save_snapshot(profile)


func _prepare_build(count: int, options: PackedStringArray) -> void:
	if options.has("signature"):
		_prepare_signature_build()
		return
	if options.has("basic"):
		return
	if not options.has("advanced"):
		for id in [&"arcane_bolt", &"chain_lightning", &"flame_aura", &"frost_touch"]:
			_player.abilities.apply_upgrade(id)
		return
	var abilities := _player.abilities
	for id in [&"arcane_bolt", &"chain_lightning", &"frost_touch"]:
		for rank in 3:
			abilities.apply_upgrade(id)
	abilities.apply_evolution(&"frozen_storm")
	var extras: Array = [&"flame_aura", &"iron_guard", &"healing_sprite"] if count == 0 else (
		[&"spirit_blades", &"thorn_volley", &"meteor_bloom"]
	)
	for id in extras:
		for rank in 3:
			abilities.apply_upgrade(id)
	if count == 0:
		abilities.apply_evolution(&"inferno_barrier")


func _talent_presented() -> bool:
	var talent := _player.get_node_or_null("CharacterTalent")
	if talent == null:
		return false
	match _player.definition.id:
		&"aster":
			return float(talent.get("_flash")) > 0.0
		&"bram":
			return float(talent.get("_protection")) > 0.0
		&"lumi":
			return float(talent.get("_pulse")) > 0.0
	return false


func _prepare_signature_build() -> void:
	var abilities := _player.abilities
	var upgrades: Array[StringName] = []
	match _player.definition.id:
		&"aster":
			upgrades = [&"arcane_bolt", &"chain_lightning", &"frost_touch"]
		&"bram":
			upgrades = [&"spirit_blades", &"flame_aura", &"iron_guard"]
		&"lumi":
			upgrades = [&"thorn_volley", &"healing_sprite", &"meteor_bloom"]
	for id in upgrades:
		while abilities.rank_of(id) < 3 and abilities.apply_upgrade(id):
			pass
	if _player.definition.id == &"bram":
		abilities.apply_evolution(&"inferno_barrier")


func _is_boss_phase(boss: Node, expected: int) -> bool:
	if is_instance_valid(boss) and int(boss.get("phase")) == expected:
		return true
	push_error("The Boss did not stay in phase %d during sampling." % expected)
	quit(2)
	return false


func _build_enemy_mix(count: int, options: PackedStringArray) -> void:
	var caverns := options.has("caverns")
	var scenes := CAVERN_SCENES if caverns else SCENES
	var variant := PRISMATIC if caverns else EMERALD
	var species := 1 if options.has("mites") else 2 if options.has("mixed") else scenes.size()
	for index in range(count):
		var elite := options.has("elite") and index == 0
		var scene := variant.enemy_scene if elite else scenes[index % species]
		var actor := scene.instantiate() as Actor
		if elite:
			actor.configure_elite(variant)
		actor.position = CAVERN_POSITIONS[index % CAVERN_POSITIONS.size()] if caverns else (
			Vector2(-155.0 + float(index % 6) * 60.0, -106.0 + floorf(index / 6.0) * 71.0))
		actor.target = _player
		actor.configure_spawn(55.0 if not caverns else 18.0, 1.0, 1.0)
		_player.get_parent().add_child(actor)
		_arena.call("_track_enemy_reward", actor)


func _emit_projectile_burst() -> void:
	if _player.abilities.bolt == null:
		return
	for index in range(8):
		var bolt := BOLT.instantiate() as Projectile
		_effects.add_child(bolt)
		var aim := Vector2.from_angle(float(index) * TAU / 8.0)
		bolt.launch(_player.global_position, aim, _player.abilities.bolt)


func _cycle_movement(frame: int) -> void:
	var directions := [&"move_right", &"move_down", &"move_left", &"move_up"]
	for action in directions:
		Input.action_release(action)
	Input.action_press(directions[floori(frame / 36.0) % directions.size()])
