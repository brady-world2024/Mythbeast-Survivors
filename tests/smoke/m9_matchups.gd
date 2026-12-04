extends SceneTree
## Exercise timed weapons against every original and M9 target through their shared combat contracts.

const Player = preload("res://features/player/player.gd")
const Actor = preload("res://features/enemies/enemy_actor.gd")
const Boss = preload("res://features/bosses/ancient_grove_beast.gd")
const Health = preload("res://features/combat/health.gd")
const PLAYER := preload("res://features/player/player.tscn")
const SLIME := preload("res://features/enemies/forest_slime.tscn")
const FANGLING := preload("res://features/enemies/swift_fangling.tscn")
const GOLEM := preload("res://features/enemies/moss_golem.tscn")
const BEAST := preload("res://features/bosses/ancient_grove_beast.tscn")
const EMERALD := preload("res://data/elites/emerald_slime.tres")
const ROYAL := preload("res://data/elites/royal_fangling.tres")

const ATTACKS := [
	[&"arcane_bolt", 100.0, 32],
	[&"flame_aura", 70.0, 90],
	[&"spirit_blades", 70.0, 12],
	[&"meteor_bloom", 130.0, 55],
	[&"thorn_volley", 150.0, 45],
]
const TARGETS := [
	["Forest Slime", SLIME, null],
	["Swift Fangling", FANGLING, null],
	["Moss Golem", GOLEM, null],
	["Emerald Slime", SLIME, EMERALD],
	["Royal Fangling", FANGLING, ROYAL],
	["Ancient Grove Beast", BEAST, null],
]

var _world: Node2D
var _effects: Node2D
var _hero: Player
var _basic: Node
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for target_data: Array in TARGETS:
		for attack: Array in ATTACKS:
			_new_world()
			var target := _spawn(target_data, Vector2(float(attack[1]), 0))
			var health := target.get_node("Health") as Health
			if attack[0] == &"arcane_bolt":
				_basic.set_physics_process(true)
			else:
				_hero.abilities.apply_upgrade(attack[0])
			await _ticks(int(attack[2]))
			_check(health.current < health.maximum, "%s damages %s" % [attack[0], target_data[0]])
	await _check_boss_builds()
	print("M9 matchup smoke: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check_boss_builds() -> void:
	_new_world()
	var beast := _spawn(TARGETS.back(), Vector2(90, 0)) as Boss
	var source := _spawn(TARGETS[0], Vector2(60, 0))
	_rank(&"chain_lightning", 3)
	_rank(&"frost_touch", 3)
	var full_speed := beast.effective_move_speed()
	_hero.abilities.on_bolt_hit(source, source.global_position, 20)
	_check(beast.health.current < beast.health.maximum and is_equal_approx(beast.effective_move_speed(), full_speed),
		"Base Chain Lightning damages the nearby Boss without applying Frost")
	_check(_hero.abilities.apply_evolution(&"frozen_storm"), "Storm build can choose Frozen Storm")
	var before := beast.health.current
	_hero.abilities.on_bolt_hit(source, source.global_position, 20)
	_check(beast.health.current < before and beast.effective_move_speed() < full_speed,
		"Frozen Storm applies real damage and slowdown to a jumped Boss")
	_hero.abilities.on_bolt_hit(beast, beast.global_position, 20)
	_check(beast.effective_move_speed() < full_speed, "Direct Arcane hits can apply Frost Touch to the Boss")

	_new_world()
	beast = _spawn(TARGETS.back(), Vector2(88, 0)) as Boss
	_rank(&"flame_aura", 3)
	_rank(&"iron_guard", 3)
	_rank(&"swift_steps", 3)
	_rank(&"healing_sprite", 1)
	_check(_hero.abilities.movement_speed(100.0) > 100.0, "Swift Wind raises the actual movement calculation")
	_check(_hero.abilities.apply_evolution(&"inferno_barrier"), "Guardian build can choose Inferno Barrier")
	var initial_hp := _hero.health.current
	before = beast.health.current
	_check(_hero.receive_damage(12) and _hero.health.current > initial_hp - 12,
		"Iron Guard mitigates a hit taken during the Boss fight")
	_check(beast.health.current == before - 10, "Inferno Barrier retaliation hits the active Boss once")
	var injured := _hero.health.current
	await _ticks(725)
	_check(_hero.health.current == mini(_hero.health.maximum, injured + 4), "Healing Sprite restores health during a Boss fight")


func _new_world() -> void:
	if is_instance_valid(_world):
		_world.free()
	_world = Node2D.new()
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	root.add_child(_world)
	_effects = Node2D.new()
	_world.add_child(_effects)
	_hero = PLAYER.instantiate() as Player
	_world.add_child(_hero)
	_hero.abilities.projectile_parent = _effects
	_basic = _hero.get_node("BasicAttack")
	_basic.set("projectile_parent", _effects)
	_basic.set_physics_process(false)


func _spawn(target_data: Array, target_position: Vector2) -> Node2D:
	var target := (target_data[1] as PackedScene).instantiate() as Node2D
	target.position = target_position
	var actor := target as Actor
	if actor != null and target_data[2] != null:
		actor.configure_elite(target_data[2])
	_world.add_child(target)
	var beast := target as Boss
	if beast != null:
		beast.start(_hero)
	target.set_physics_process(false)
	(target.get_node("Health") as Health).configure(400)
	return target


func _rank(id: StringName, amount: int) -> void:
	for index in amount:
		_hero.abilities.apply_upgrade(id)


func _ticks(amount: int) -> void:
	for index in amount:
		await physics_frame


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
	return condition
