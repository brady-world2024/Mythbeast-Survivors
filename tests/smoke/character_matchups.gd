extends SceneTree
## Controlled target distances isolate loadout and difficulty effects from wave RNG.

const Roster := preload("res://data/character_roster.gd")
const Character := preload("res://data/definitions/character_definition.gd")
const Difficulty := preload("res://data/definitions/difficulty_definition.gd")
const Player := preload("res://features/player/player.gd")
const Actor := preload("res://features/enemies/enemy_actor.gd")
const Boss := preload("res://features/bosses/ancient_grove_beast.gd")
const Health := preload("res://features/combat/health.gd")
const Treasure := preload("res://features/progression/treasure_rewards.gd")
const HERO := preload("res://features/player/player.tscn")
const SLIME := preload("res://features/enemies/forest_slime.tscn")
const BEAST := preload("res://features/bosses/ancient_grove_beast.tscn")
const EMERALD := preload("res://data/elites/emerald_slime.tres")
const DIFFICULTIES: Array[Difficulty] = [
	preload("res://data/progression/normal.tres"),
	preload("res://data/progression/hard.tres"),
]
const BUILDS := {
	&"aster": [&"arcane_bolt", &"arcane_bolt", &"arcane_bolt", &"meteor_bloom", &"meteor_bloom"],
	&"bram": [&"spirit_blades", &"spirit_blades", &"flame_aura", &"flame_aura", &"flame_aura"],
	&"lumi": [&"thorn_volley", &"thorn_volley", &"meteor_bloom", &"meteor_bloom", &"healing_sprite"],
}

var _world: Node2D
var _hero: Player
var _effects: Node2D
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for hero in Roster.new().characters():
		_check_m9_builds(hero)
		for difficulty in DIFFICULTIES:
			await _compare_damage(hero, difficulty)
	if is_instance_valid(_world):
		_world.free()
	print("Character matchup smoke: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check_m9_builds(hero: Character) -> void:
	_prepare(hero)
	if _hero.abilities.rank_of(&"arcane_bolt") == 0:
		_check(_hero.abilities.apply_upgrade(&"arcane_bolt") and _hero.abilities.bolt != null,
			"%s can learn the bolt which drives Frozen Storm" % hero.id)
	for target in [&"chain_lightning", &"frost_touch"]:
		for rank in range(3):
			_hero.abilities.apply_upgrade(target)
	_check(_hero.abilities.apply_evolution(&"frozen_storm"), "%s can build Frozen Storm" % hero.id)

	_prepare(hero)
	_check(not _hero.abilities.has_evolution(&"frozen_storm"), "%s starts without prior evolutions" % hero.id)
	for target in [&"flame_aura", &"iron_guard"]:
		for rank in range(3):
			_hero.abilities.apply_upgrade(target)
	_check(_hero.abilities.apply_evolution(&"inferno_barrier"), "%s can build Inferno Barrier" % hero.id)
	var rng := RandomNumberGenerator.new()
	rng.seed = 104
	var offers := Treasure.new().roll(_hero, rng, 4)
	_check(_reward(offers, Treasure.ABILITY_BOOST).has("ability_id")
		and _reward(offers, Treasure.HEALING_DEW).is_empty(), "%s can boost abilities while a full hero has no Healing Dew" % hero.id)
	_hero.health.damage(45)
	var run_treasure := Treasure.new()
	offers = run_treasure.roll(_hero, rng, 4)
	var expected := mini(_hero.health.maximum, _hero.health.current + roundi(_hero.health.maximum * 0.25))
	_check(run_treasure.apply(_hero, _reward(offers, Treasure.HEALING_DEW)) and _hero.health.current == expected,
		"%s healing treasure uses the character's own maximum HP" % hero.id)
	_check(run_treasure.apply(_hero, _reward(offers, Treasure.ARCANE_SURGE)) and _hero.abilities.magic_damage(100.0) == 112,
		"%s receives the shared Arcane Surge modifier" % hero.id)

	_prepare(hero)
	for ability in _hero.abilities.roll_choices(rng, 20):
		if _hero.abilities.rank_of(ability.id) == 0:
			_hero.abilities.apply_upgrade(ability.id)
	var choices := _hero.abilities.roll_choices(rng, 20)
	_check(choices.size() == 6 and choices.all(func(choice: Resource) -> bool:
		return _hero.abilities.rank_of(choice.id) == 1), "%s starts with occupied slots and caps at six abilities" % hero.id)
	_check(not choices.is_empty() and _hero.abilities.apply_upgrade(choices[0].id),
		"%s can upgrade an owned skill at capacity" % hero.id)


func _compare_damage(hero: Character, difficulty: Difficulty) -> void:
	_prepare(hero)
	var normal := _spawn_slime(difficulty, false)
	var first := await _measure_kill(normal)
	_check(first.y > 0, "%s starter defeats a %s Slime" % [hero.id, difficulty.id])
	_prepare(hero)
	var elite := _spawn_slime(difficulty, true)
	var elite_ttk := await _measure_kill(elite)
	_check(elite_ttk.y > 0, "%s starter defeats a %s Emerald Slime" % [hero.id, difficulty.id])

	_prepare(hero)
	for id in BUILDS[hero.id]:
		_hero.abilities.apply_upgrade(id)
	var beast := BEAST.instantiate() as Boss
	beast.configure_difficulty(difficulty.boss_hp_multiplier, difficulty.boss_damage_multiplier)
	beast.position = Vector2(70, 0)
	_world.add_child(beast)
	beast.start(_hero)
	beast.set_physics_process(false)
	var initial_hp := beast.health.current
	var incoming := roundi(12.0 * difficulty.boss_damage_multiplier)
	_hero.receive_damage(incoming)
	await _ticks(35)
	_hero.receive_damage(incoming)
	var lost := _hero.health.maximum - _hero.health.current
	await _ticks(685)
	var boss_damage := initial_hp - beast.health.current
	await _ticks(15)
	var healed := _hero.health.current - (_hero.health.maximum - lost)
	_check(boss_damage > 0 and lost > 0, "%s deals and receives damage in a %s Boss fixture" % [hero.id, difficulty.id])
	if hero.id == &"lumi":
		_check(healed == 5, "Lumi's second-rank companion heals the expected amount")
	print("Balance character=%s difficulty=%s normal_first_frames=%d normal_kill_frames=%d elite_first_frames=%d elite_kill_frames=%d boss_damage_12s=%d hp_lost_two_hits=%d hp_healed_12_25s=%d" %
		[hero.id, difficulty.id, first.x, first.y, elite_ttk.x, elite_ttk.y, boss_damage, lost, healed])


func _prepare(character: Character) -> void:
	if is_instance_valid(_world):
		_world.free()
	_world = Node2D.new()
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	root.add_child(_world)
	_effects = Node2D.new()
	_world.add_child(_effects)
	_hero = HERO.instantiate() as Player
	_hero.configure_run(character)
	_world.add_child(_hero)
	_hero.abilities.projectile_parent = _effects
	_hero.basic_attack.set("projectile_parent", _effects)


func _spawn_slime(difficulty: Difficulty, elite: bool) -> Health:
	var foe := SLIME.instantiate() as Actor
	foe.position = Vector2(70, 0)
	if elite:
		foe.configure_elite(EMERALD)
	foe.configure_spawn(difficulty.enemy_hp_multiplier, difficulty.enemy_speed_multiplier, difficulty.enemy_damage_multiplier)
	_world.add_child(foe)
	foe.set_physics_process(false)
	return foe.health


func _measure_kill(health: Health) -> Vector2i:
	var marker := Vector2i.ZERO
	var maximum := health.maximum
	for frame in range(1, 3601):
		await physics_frame
		if not is_instance_valid(health) or health.current <= 0:
			return Vector2i(frame if marker.x == 0 else marker.x, frame)
		if marker.x == 0 and health.current < maximum:
			marker.x = frame
	return marker


func _reward(offers: Array[Dictionary], id: StringName) -> Dictionary:
	for offer in offers:
		if offer.id == id:
			return offer
	return {}


func _ticks(count: int) -> void:
	for frame in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr(label)
