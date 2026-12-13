extends SceneTree
## Verify the existing loadouts and combat contracts against the new cavern targets.

const Roster = preload("res://data/character_roster.gd")
const Character = preload("res://data/definitions/character_definition.gd")
const Difficulty = preload("res://data/definitions/difficulty_definition.gd")
const Elite = preload("res://data/definitions/elite_variant_definition.gd")
const Actor = preload("res://features/enemies/enemy_actor.gd")
const Guardian = preload("res://features/bosses/prismheart_guardian.gd")
const Health = preload("res://features/combat/health.gd")
const Player = preload("res://features/player/player.gd")
const HERO = preload("res://features/player/player.tscn")
const CAVERN = preload("res://features/levels/crystal_caverns/cavern_environment.tscn")
const MITE = preload("res://features/enemies/crystal_mite.tscn")
const BAT = preload("res://features/enemies/glimmer_bat.tscn")
const SENTINEL = preload("res://features/enemies/geode_sentinel.tscn")
const PRISMHEART = preload("res://features/bosses/prismheart_guardian.tscn")
const NORMAL = preload("res://data/progression/normal.tres")
const HARD = preload("res://data/progression/hard.tres")

const ARENA := Rect2(-270.0, -480.0, 540.0, 960.0)
const TARGETS := [
	["Crystal Mite", MITE, null],
	["Glimmer Bat", BAT, null],
	["Geode Sentinel", SENTINEL, null],
	["Prismatic Mite", MITE, preload("res://data/elites/prismatic_mite.tres")],
	["Prismatic Sentinel", SENTINEL, preload("res://data/elites/prismatic_sentinel.tres")],
	["Prismheart Guardian", PRISMHEART, null],
]
const ATTACKS := [
	[&"arcane_bolt", 100.0, 32],
	[&"flame_aura", 70.0, 90],
	[&"spirit_blades", 70.0, 12],
	[&"meteor_bloom", 130.0, 55],
	[&"thorn_volley", 150.0, 45],
]
const BUILDS := {
	&"aster": {&"arcane_bolt": 5, &"meteor_bloom": 4, &"frost_touch": 3, &"iron_guard": 2},
	&"bram": {&"spirit_blades": 5, &"flame_aura": 5, &"iron_guard": 3, &"healing_sprite": 2},
	&"lumi": {&"thorn_volley": 5, &"meteor_bloom": 4, &"iron_guard": 3, &"healing_sprite": 2},
}

var _world: Node2D
var _effects: Node2D
var _hero: Player
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_attack_matchups()
	await _test_status_and_evolutions()
	await _test_support()
	await _test_talents()
	for character in Roster.new().characters():
		for difficulty: Difficulty in [NORMAL, HARD]:
			await _fight_guardian(character, difficulty)
	_world.free()
	print("Caverns matchup smoke: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _test_attack_matchups() -> void:
	for target_data: Array in TARGETS:
		for attack: Array in ATTACKS:
			_new_world()
			var target := _spawn(target_data, Vector2(float(attack[1]), 0.0))
			var health := target.get_node("Health") as Health
			health.configure(400)
			if attack[0] == &"arcane_bolt":
				_hero.basic_attack.set_physics_process(true)
			else:
				_hero.abilities.apply_upgrade(attack[0])
			await _ticks(int(attack[2]))
			_check(health.current < health.maximum, "%s damages %s" % [attack[0], target_data[0]])


func _test_status_and_evolutions() -> void:
	for target_data: Array in TARGETS:
		_new_world()
		var source := _spawn(TARGETS[0], Vector2(65.0, 0.0))
		var target := _spawn(target_data, Vector2(130.0, 0.0))
		var health := target.get_node("Health") as Health
		health.configure(400)
		var full_speed := float(target.call("effective_move_speed"))
		_rank_to(&"chain_lightning", 3)
		_rank_to(&"frost_touch", 3)
		_hero.abilities.on_bolt_hit(source, source.global_position, 20)
		_check(health.current == 385 and is_equal_approx(float(target.call("effective_move_speed")), full_speed),
			"Base Chain Lightning strikes %s once without changing its speed" % target_data[0])
		_check(_hero.abilities.apply_evolution(&"frozen_storm"), "Frozen Storm evolves from both rank-three skills")
		_hero.abilities.on_bolt_hit(source, source.global_position, 20)
		_check(health.current == 368 and float(target.call("effective_move_speed")) < full_speed,
			"Frozen Storm damages and slows %s through the shared bolt-hit path" % target_data[0])

		_new_world()
		target = _spawn(target_data, Vector2(85.0, 0.0))
		health = target.get_node("Health") as Health
		health.configure(400)
		full_speed = float(target.call("effective_move_speed"))
		_rank_to(&"frost_touch", 1)
		_hero.basic_attack.set_physics_process(true)
		await _ticks(32)
		_check(health.current < 400 and float(target.call("effective_move_speed")) < full_speed,
			"A real Arcane Bolt applies Frost Touch to %s" % target_data[0])

		_new_world()
		target = _spawn(target_data, Vector2(80.0, 0.0))
		health = target.get_node("Health") as Health
		health.configure(400)
		_rank_to(&"flame_aura", 3)
		_rank_to(&"iron_guard", 3)
		_check(_hero.abilities.apply_evolution(&"inferno_barrier"), "Inferno Barrier evolves from both rank-three skills")
		await _ticks(3)
		_check(health.current == 391, "Inferno Barrier upgrades the automatic aura pulse against %s" % target_data[0])
		_hero.receive_damage(16)
		_check(health.current == 381 and not _hero.receive_damage(16) and health.current == 381,
			"Inferno Barrier retaliates once against %s after an accepted impact" % target_data[0])


func _test_support() -> void:
	_new_world()
	var boss := _spawn(TARGETS.back(), Vector2(175.0, 0.0)) as Guardian
	var baseline := _hero.effective_move_speed()
	_rank_to(&"swift_steps", 1)
	_hero.move_direction = Vector2.UP
	await _ticks(23)
	_check(_hero.effective_move_speed() > baseline and absf(_hero.position.y) > baseline * 21.0 / 60.0,
		"Swift Steps raises real movement through the Caverns floor")
	_hero.move_direction = Vector2.ZERO
	_rank_to(&"iron_guard", 3)
	_rank_to(&"healing_sprite", 1)
	boss.set_physics_process(true)
	for frame in range(310):
		if boss.attack_state == Guardian.State.RESONANCE_WARNING or _hero.health.current < 100:
			break
		await physics_frame
	var wounded := _hero.health.current
	_check(wounded == 100 - _hero.abilities.damage_after_guard(boss._config.lance_damage) and wounded > 86,
		"Iron Guard mitigates an actual Crystal Lance")
	boss.stop_combat()
	await _ticks(730)
	_check(_hero.health.current == wounded + 4, "Healing Sprite restores four HP lost to the Caverns boss")


func _test_talents() -> void:
	var roster := Roster.new()
	_new_world(roster.find(&"aster"))
	var primary := _spawn(TARGETS.back(), Vector2(112, 0)) as Guardian
	var alternate := _spawn(TARGETS[1], Vector2(-100, 90)) as Actor
	_hero.basic_attack.set_physics_process(true)
	await _ticks(215)
	_check(primary.health.current == 625 and alternate.health.current == alternate.health.maximum - 5,
		"Aster's fifth bolt hits Prismheart and Starlit Echo hits a nearby Glimmer Bat")

	_new_world(roster.find(&"bram"))
	var attacking := _spawn(TARGETS.back(), Vector2(176, 0)) as Guardian
	attacking.set_physics_process(true)
	for frame in range(300):
		if _hero.health.current < _hero.health.maximum:
			break
		await physics_frame
	_check(_hero.health.current == 106 and _hero.abilities.damage_after_guard(100) == 85,
		"A Crystal Lance triggers Bram's Rooted Courage on a real hit")

	_new_world(roster.find(&"lumi"))
	_hero.abilities.effect_for(&"thorn_volley").set_physics_process(false)
	var target := _spawn(TARGETS.back(), Vector2(147, 0)) as Guardian
	await _ticks(245)
	_check(target.health.current == target.health.maximum - 6,
		"Lumi's Companion Bond hits Prismheart through the shared combat target group")


func _fight_guardian(character: Character, difficulty: Difficulty) -> void:
	_new_world(character)
	_hero.position = Vector2(-82.0, 0.0)
	var starts_correctly := _hero.health.maximum == character.max_health
	for skill in character.starting_abilities:
		starts_correctly = starts_correctly and _hero.abilities.rank_of(skill) == character.starting_abilities[skill]
	_check(starts_correctly and _hero.has_node("CharacterTalent"),
		"%s enters the Caverns with its own health, skills and talent" % character.id)
	for skill in BUILDS[character.id]:
		_rank_to(skill, BUILDS[character.id][skill])
	if character.id == &"bram":
		_hero.abilities.apply_evolution(&"inferno_barrier")
	var boss := PRISMHEART.instantiate() as Guardian
	boss.position = Vector2(78.0, 0.0)
	boss.configure_arena(ARENA)
	boss.configure_difficulty(difficulty.boss_hp_multiplier, difficulty.boss_damage_multiplier)
	_world.add_child(boss)
	var phases: Array[int] = []
	var defeats: Array[bool] = []
	boss.phase_changed.connect(func(phase: int) -> void: phases.append(phase))
	boss.defeated.connect(func() -> void: defeats.append(true))
	boss.start(_hero)
	_hero.basic_attack.set_physics_process(true)
	for frame in range(1, 4201):
		if not defeats.is_empty() or not _hero.health.is_alive():
			print("Caverns character=%s difficulty=%s frames=%d hp_left=%d defeated=%s" % [
				character.id, difficulty.id, frame, _hero.health.current, not defeats.is_empty()])
			break
		_hero.move_direction = _steer(boss, 75.0 if character.id == &"bram" else 146.0)
		await physics_frame
	_check(phases == [2] and defeats == [true] and _hero.health.is_alive(),
		"%s wins an active %s Prismheart fight through ordinary attacks and movement" % [character.id, difficulty.id])


func _steer(boss: Guardian, preferred_distance: float) -> Vector2:
	var direction := Vector2.ZERO
	var best := _movement_score(_hero.global_position, boss, preferred_distance)
	for index in range(8):
		var step := Vector2.from_angle(TAU * float(index) / 8.0)
		var motion := step * 22.0
		var candidate := _hero.global_position + motion
		if not ARENA.grow(-20.0).has_point(candidate) or _hero.test_move(_hero.global_transform, motion):
			continue
		var score := _movement_score(candidate, boss, preferred_distance)
		if score < best:
			best = score
			direction = step
	return direction


func _movement_score(point: Vector2, boss: Guardian, preferred_distance: float) -> float:
	var score := absf(point.distance_to(boss.global_position) - preferred_distance)
	match boss.attack_state:
		Guardian.State.LANCE_WARNING, Guardian.State.LANCE_FLIGHT:
			var tip := boss._origin + boss._lance_direction * boss._lance_distance
			var closest := Geometry2D.get_closest_point_to_segment(point, boss._origin, tip)
			score += maxf(0.0, 46.0 - point.distance_to(closest)) * 10.0
		Guardian.State.SHARDFALL_WARNING:
			for center in boss._shard_points:
				score += maxf(0.0, boss._config.shard_radius + 11.0 - point.distance_to(center)) * 10.0
		Guardian.State.RESONANCE_WARNING, Guardian.State.RESONANCE_WAVE:
			var angle := boss._origin.angle_to_point(point)
			var offset := absf(angle_difference(angle, boss._gap_angle))
			score += maxf(0.0, offset - boss._gap_half_angle() + 0.16) * 180.0
	return score


func _new_world(character: Character = null) -> void:
	if is_instance_valid(_world):
		_world.free()
	_world = Node2D.new()
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	root.add_child(_world)
	_world.add_child(CAVERN.instantiate())
	_effects = Node2D.new()
	_world.add_child(_effects)
	_hero = HERO.instantiate() as Player
	if character != null:
		_hero.configure_run(character)
	_world.add_child(_hero)
	_hero.abilities.projectile_parent = _effects
	_hero.basic_attack.set("projectile_parent", _effects)
	_hero.basic_attack.set_physics_process(false)


func _spawn(target_data: Array, at: Vector2) -> Node2D:
	var target := (target_data[1] as PackedScene).instantiate() as Node2D
	target.position = at
	var actor := target as Actor
	if actor != null:
		if target_data[2] != null:
			actor.configure_elite(target_data[2] as Elite)
		actor.target = _hero
	_world.add_child(target)
	var boss := target as Guardian
	if boss != null:
		boss.configure_arena(ARENA)
		boss.start(_hero)
	target.set_physics_process(false)
	return target


func _rank_to(id: StringName, rank: int) -> void:
	for step in range(_hero.abilities.rank_of(id), rank):
		_check(_hero.abilities.apply_upgrade(id), "The build can upgrade %s" % id)


func _ticks(count: int) -> void:
	for frame in range(count):
		await physics_frame


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("Caverns matchup check failed: " + label)
