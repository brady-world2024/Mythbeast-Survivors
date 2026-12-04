extends SceneTree

const PLAYER := preload("res://features/player/player.tscn")
const SLIME := preload("res://features/enemies/forest_slime.tscn")
const Health := preload("res://features/combat/health.gd")
const CHAIN := &"chain_lightning"
const FROST := &"frost_touch"
const AURA := &"flame_aura"
const GUARD := &"iron_guard"

var _world: Node2D
var _player: CharacterBody2D
var _abilities: Node
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_build_player()
	if _check(_abilities.has_method("roll_upgrade_choices"), "Level-up shares one pool for base and evolution choices"):
		_test_eligibility()
		_test_frozen_storm()
		await _test_inferno_barrier()
	print("Evolution smoke: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _build_player() -> void:
	if is_instance_valid(_world):
		_world.free()
	_world = Node2D.new()
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	root.add_child(_world)
	_player = PLAYER.instantiate() as CharacterBody2D
	_world.add_child(_player)
	_abilities = _player.get_node("%Abilities")


func _test_eligibility() -> void:
	var evolution_script := load("res://data/definitions/evolution_definition.gd") as Script
	var chain_evolution: Resource = evolution_script.new()
	chain_evolution.set("id", &"test_storm")
	chain_evolution.set("enhanced_ability", CHAIN)
	chain_evolution.set("prerequisites", {CHAIN: 3, FROST: 3})
	var aura_evolution: Resource = evolution_script.new()
	aura_evolution.set("id", &"test_barrier")
	aura_evolution.set("enhanced_ability", AURA)
	aura_evolution.set("prerequisites", {AURA: 3, GUARD: 3})
	var catalog: Array = _abilities.get("evolution_catalog").duplicate()
	catalog.assign([chain_evolution, aura_evolution])
	_abilities.set("evolution_catalog", catalog)

	_check(not _abilities.call("apply_evolution", &"test_storm")
		and not _offers(90, 20).has(&"test_storm"), "Locked evolutions cannot be offered or applied")
	_rank_up(CHAIN, 3)
	_rank_up(FROST, 2)
	_check(not _abilities.call("can_evolve", &"test_storm"), "Both minimum ranks are required")
	_rank_up(FROST, 1)
	_check(_offers(90, 20).count(&"test_storm") == 1
		and _offers(17, 3) == _offers(17, 3), "Eligible recipes join the same seeded unique offer pool")
	_check(not _abilities.call("has_evolution", &"test_storm"), "Meeting the recipe does not evolve automatically")
	_abilities.set("evolution_capacity", 1)
	paused = true
	_check(_abilities.call("apply_evolution", &"test_storm")
		and not _abilities.call("apply_evolution", &"test_storm"),
		"An evolution can be chosen once while upgrade selection pauses the world")
	paused = false
	_rank_up(AURA, 3)
	_rank_up(GUARD, 3)
	_check(not _abilities.call("apply_evolution", &"test_barrier") and not _offers(90, 20).has(&"test_storm"),
		"Acquired cards disappear and the separate evolution capacity is respected")
	_abilities.set("evolution_capacity", 2)
	_check(_abilities.call("apply_evolution", &"test_barrier") and _abilities.call("rank_of", CHAIN) == 3,
		"Both recipes can be chosen without consuming or changing their base ranks")
	_build_player()
	_check(not _abilities.call("has_evolution", &"test_storm") and _abilities.call("rank_of", CHAIN) == 0,
		"Evolution ownership belongs only to the current hero")


func _test_frozen_storm() -> void:
	_build_player()
	_rank_up(CHAIN, 3)
	_rank_up(FROST, 3)
	if not _check(_abilities.call("apply_evolution", &"frozen_storm"), "Frozen Storm is the authored Chain Lightning and Frost Touch evolution"):
		return
	var primary := _spawn_target(Vector2(100, 0))
	var targets: Array[CharacterBody2D] = [
		_spawn_target(Vector2(150, 0)), _spawn_target(Vector2(220, 0)),
		_spawn_target(Vector2(290, 0)), _spawn_target(Vector2(360, 0)),
	]
	_abilities.call("on_bolt_hit", primary, primary.global_position, 10)
	_check(_health(primary).current == 30 and _health(targets[3]).current == 30,
		"The initial bolt victim and targets beyond three jumps receive no chain damage")
	for target in targets.slice(0, 3):
		_check(_health(target).current == 21 and is_equal_approx(target.call("effective_move_speed"), 56.0),
			"Each valid jump takes the enhanced damage once and receives Frost Touch")


func _test_inferno_barrier() -> void:
	_build_player()
	_rank_up(AURA, 3)
	_rank_up(GUARD, 3)
	if not _check(_abilities.call("apply_evolution", &"inferno_barrier"), "Inferno Barrier is the authored Flame Aura and Iron Guard evolution"):
		return
	var nearby := _spawn_target(Vector2(65, 0))
	var extended := _spawn_target(Vector2(121, 0))
	var outside := _spawn_target(Vector2(142, 0))
	_health(nearby).configure(200)
	_abilities.call("_pulse_aura")
	_check(_health(nearby).current == 191 and _health(extended).current == 21 and _health(outside).current == 30,
		"An evolved aura applies its damage and radius bonuses once")
	_check(_player.call("receive_damage", 8) and _health(nearby).current == 181 and _health(extended).current == 21,
		"An actual hit triggers a separate short-range retaliation")
	_check(not _player.call("receive_damage", 8) and _health(nearby).current == 181,
		"Invulnerability prevents retaliation from rejected hits")
	for frame in 30:
		await physics_frame
	_check(_player.call("receive_damage", 8) and _health(nearby).current == 181,
		"A second applied hit does not bypass the retaliation cooldown")
	paused = true
	var old_cooldown: float = _abilities.get("_retaliation_cooldown")
	for frame in 20:
		await physics_frame
	_check(is_equal_approx(_abilities.get("_retaliation_cooldown"), old_cooldown),
		"Pause preserves the retaliation cooldown")
	paused = false
	for frame in 240:
		await physics_frame
	var before := _health(nearby).current
	_check(_player.call("receive_damage", 8) and _health(nearby).current == before - 10,
		"The retaliation becomes available again after active play")
	before = _health(nearby).current
	_health(_player).damage(1000)
	_check(_health(nearby).current == before, "A lethal hit cannot trigger a post-death retaliation")


func _spawn_target(at: Vector2) -> CharacterBody2D:
	var target := SLIME.instantiate() as CharacterBody2D
	target.position = at
	_world.add_child(target)
	target.set_physics_process(false)
	return target


func _health(body: Node) -> Health:
	return body.get_node("Health") as Health


func _offers(seed_value: int, count: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return _abilities.call("roll_upgrade_choices", rng, count).map(func(choice: Resource): return choice.get("id"))


func _rank_up(id: StringName, count: int) -> void:
	for step in count:
		_abilities.call("apply_upgrade", id)


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
	return condition
