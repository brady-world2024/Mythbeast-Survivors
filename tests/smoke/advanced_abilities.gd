extends SceneTree

const PLAYER := preload("res://features/player/player.tscn")
const SLIME := preload("res://features/enemies/forest_slime.tscn")
const Health = preload("res://features/combat/health.gd")
const ARCANE_BOLT := &"arcane_bolt"
const SPIRIT_BLADES := &"spirit_blades"
const METEOR_BLOOM := &"meteor_bloom"
const THORN_VOLLEY := &"thorn_volley"
const HEALING_SPRITE := &"healing_sprite"

var _world: Node2D
var _player: CharacterBody2D
var _abilities: Node
var _projectiles: Node2D
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_capacity()
	_check_magic_damage()
	await _check_spirit_blades()
	await _check_meteor_bloom()
	await _check_thorn_volley()
	await _check_healing_sprite()
	_check_catalog()
	print("Advanced abilities smoke: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _build_world() -> void:
	if is_instance_valid(_world):
		_world.free()
	_world = Node2D.new()
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	root.add_child(_world)
	_player = PLAYER.instantiate() as CharacterBody2D
	_world.add_child(_player)
	_abilities = _player.get_node("%Abilities")
	_projectiles = Node2D.new()
	_world.add_child(_projectiles)
	if _abilities.has_method("magic_damage"):
		_abilities.set("projectile_parent", _projectiles)


func _check_capacity() -> void:
	_build_world()
	var configured = _abilities.get("base_ability_capacity")
	if not _check(configured == 6, "The default build holds six base abilities"):
		return
	_abilities.set("base_ability_capacity", 3)
	_check(_upgrade(&"chain_lightning") and _upgrade(&"frost_touch"),
		"A build can add two abilities beside its starting Arcane Bolt")
	_check(not _upgrade(&"flame_aura") and _rank(&"flame_aura") == 0,
		"A full build cannot unlock a fourth ability")
	_check(_upgrade(ARCANE_BOLT) and _rank(ARCANE_BOLT) == 2,
		"A full build can still improve an owned ability")
	var random := RandomNumberGenerator.new()
	random.seed = 640
	var offers: Array = _abilities.call("roll_choices", random, 20)
	_check(offers.size() == 3 and offers.all(func(offer: Resource) -> bool:
		return _rank(offer.get("id")) > 0), "A full build rolls only upgrades for owned abilities")
	_abilities.set("base_ability_capacity", 2)
	_check(_rank(&"frost_touch") == 1 and _upgrade(&"frost_touch"),
		"Lowering capacity preserves the rank and eligibility of existing abilities")


func _check_magic_damage() -> void:
	_build_world()
	_player.call("initialize_run_bonuses", 0, 1.2, 1.0)
	if not _check(_abilities.has_method("magic_damage"), "New effects share the run's magic damage calculation"):
		return
	_check(int(_abilities.call("magic_damage", 10.0)) == 12,
		"Effective magic damage derives from the permanent multiplier")
	_upgrade(ARCANE_BOLT)
	_player.call("initialize_run_bonuses", 0, 1.2, 1.0)
	var bolt := _abilities.get("bolt") as Resource
	_check(int(bolt.get("damage")) == 16 and int(_abilities.call("magic_damage", 10.0)) == 12,
		"Repeated setup derives both magic damage and bolt damage from base values")


func _check_spirit_blades() -> void:
	_build_world()
	if not _check(_upgrade(SPIRIT_BLADES), "Spirit Blades unlocks through the run catalog"):
		return
	var nearby := _spawn_slime(Vector2(70, 0))
	var distant := _spawn_slime(Vector2(230, 0))
	var neutral := _spawn_slime(Vector2(-70, 0))
	neutral.remove_from_group(&"combat_enemies")
	await _ticks(12)
	_check(_health(nearby).current == 22, "Orbit contact deals one hit during sustained overlap")
	_check(_health(distant).current == 30 and _health(neutral).current == 30,
		"Spirit Blades filters out distant and noncombat bodies")
	paused = true
	await _ticks(65)
	_check(_health(nearby).current == 22, "Pausing freezes orbit and hit cooldowns")
	paused = false
	await _ticks(54)
	_check(_health(nearby).current == 14, "A later orbit hits after the per-target cooldown")
	var controller := _abilities.get_node_or_null("SpiritBlades")
	for expected_rank in range(2, 6):
		_check(_upgrade(SPIRIT_BLADES) and _rank(SPIRIT_BLADES) == expected_rank,
			"Spirit Blades reaches rank %d" % expected_rank)
	_check(controller != null and _abilities.get_node("SpiritBlades") == controller and not _upgrade(SPIRIT_BLADES),
		"Upgrades preserve one orbit controller and stop at rank five")
	_health(_player).damage(1000)
	await _ticks(65)
	_check(not is_instance_valid(controller) and _health(nearby).current == 14,
		"Death removes the orbit controller and stops its damage")


func _check_meteor_bloom() -> void:
	_build_world()
	if not _check(_upgrade(METEOR_BLOOM), "Meteor Bloom unlocks through the run catalog"):
		return
	await _ticks(14)
	var lone := _spawn_slime(Vector2(-100, 0))
	var cluster := _spawn_slime(Vector2(135, 0))
	var moving := _spawn_slime(Vector2(167, 22))
	await _ticks(20)
	_check(_health(cluster).current == 30, "Meteor Bloom waits through its impact warning")
	cluster.position = Vector2(260, 100)
	var replacement := _spawn_slime(Vector2(121, 31))
	paused = true
	await _ticks(60)
	_check(_health(moving).current == 30, "Pausing freezes a meteor before impact")
	paused = false
	await _ticks(28)
	_check(_health(moving).current == 6 and _health(replacement).current == 6,
		"One impact damages every current target at the locked cluster position exactly once")
	_check(_health(lone).current == 30 and _health(cluster).current == 30,
		"The impact leaves the lone enemy and a target that left the warning unharmed")
	await _ticks(60)
	_check(_health(moving).current == 6, "The meteor's impact animation cannot deal additional damage")
	for expected_rank in range(2, 6):
		_check(_upgrade(METEOR_BLOOM) and _rank(METEOR_BLOOM) == expected_rank,
			"Meteor Bloom reaches rank %d" % expected_rank)
	_check(not _upgrade(METEOR_BLOOM), "Meteor Bloom stops at rank five")
	_build_world()
	var survives_transition := _spawn_slime(Vector2(135, 0))
	_upgrade(METEOR_BLOOM)
	await _ticks(13)
	_abilities.call("clear_transient_effects")
	await _ticks(55)
	_check(_health(survives_transition).current == 30, "The wave transition cancels a pending meteor")


func _check_thorn_volley() -> void:
	_build_world()
	if not _check(_upgrade(THORN_VOLLEY), "Thorn Volley unlocks through the run catalog"):
		return
	_upgrade(&"frost_touch")
	_upgrade(&"chain_lightning")
	var primary := _spawn_slime(Vector2(172, 0))
	var behind := _spawn_slime(Vector2(232, 0))
	await _ticks(3)
	var shots := _projectiles.get_children()
	if _check(shots.size() == 3, "Rank one emits three projectiles"):
		var left := shots[0] as CharacterBody2D
		var center := shots[1] as CharacterBody2D
		var right := shots[2] as CharacterBody2D
		_check(is_equal_approx(left.velocity.angle(), deg_to_rad(-15.0)) and
			is_equal_approx(center.velocity.angle(), 0.0) and
			is_equal_approx(right.velocity.angle(), deg_to_rad(15.0)), "Thorn trajectories form a fixed 30-degree fan")
	paused = true
	await _ticks(90)
	_check(_health(primary).current == 30 and _projectiles.get_child_count() == 3,
		"Pausing freezes both Thorn projectiles and their lifetime")
	paused = false
	await _ticks(44)
	_check(_health(primary).current == 22 and _health(behind).current == 30 and
		is_equal_approx(float(primary.call("effective_move_speed")), 80.0),
		"A thorn hits once without activating Arcane Bolt's Frost or Chain effects")
	await _ticks(50)
	_check(_projectiles.get_child_count() == 0, "Unused thorns expire after the configured lifetime")
	for goal in [3, 5]:
		_build_world()
		_spawn_slime(Vector2(172, 0))
		for expected_rank in range(1, goal + 1):
			_upgrade(THORN_VOLLEY)
		await _ticks(3)
		_check(_rank(THORN_VOLLEY) == goal and _projectiles.get_child_count() == goal + 2,
			"Thorn Volley rank %d fires %d projectiles" % [goal, goal + 2])
	_check(not _upgrade(THORN_VOLLEY), "Thorn Volley stops at rank five")


func _check_healing_sprite() -> void:
	_build_world()
	if not _check(_upgrade(HEALING_SPRITE), "Healing Sprite unlocks through the run catalog"):
		return
	var health := _health(_player)
	health.damage(9)
	var companion := _abilities.get_node_or_null("HealingSprite")
	await _ticks(400)
	_check(health.current == health.maximum - 9, "The healing companion observes its first interval")
	paused = true
	await _ticks(420)
	_check(health.current == health.maximum - 9, "Pausing freezes companion healing")
	paused = false
	await _ticks(330)
	_check(health.current == health.maximum - 5, "Healing Sprite restores four HP at rank one")
	await _ticks(720)
	_check(health.current == health.maximum - 1, "Healing Sprite waits a full interval before healing again")
	await _ticks(720)
	_check(health.current == health.maximum, "Healing Sprite clamps its healing at maximum HP")
	for expected_rank in range(2, 6):
		_check(_upgrade(HEALING_SPRITE) and _rank(HEALING_SPRITE) == expected_rank,
			"Healing Sprite reaches rank %d" % expected_rank)
	_check(companion != null and _abilities.get_node("HealingSprite") == companion and not _upgrade(HEALING_SPRITE),
		"Upgrading Healing Sprite keeps one companion and stops at rank five")
	health.damage(health.maximum)
	await _ticks(730)
	_check(health.current == 0 and not is_instance_valid(companion), "Death removes the companion and prevents revival")
	_build_world()
	_check(_rank(ARCANE_BOLT) == 1 and _rank(HEALING_SPRITE) == 0 and _abilities.get_child_count() == 0,
		"A fresh run has no temporary effects or companion ranks")


func _check_catalog() -> void:
	var catalog: Array = _abilities.get("catalog")
	var ids: Array[StringName] = []
	for ability: Resource in catalog:
		ids.append(ability.get("id"))
	_check(ids.size() == 10 and ids.all(func(id: StringName) -> bool: return ids.count(id) == 1),
		"The run catalog contains ten unique base abilities")
	for id in [SPIRIT_BLADES, METEOR_BLOOM, THORN_VOLLEY, HEALING_SPRITE]:
		var definition := _abilities.call("definition_for", id) as Resource
		_check(definition != null and definition.get("icon") != null and definition.get("effect_script") != null
			and int(definition.get("max_rank")) == 5, "%s has a configured icon, effect and five ranks" % id)


func _spawn_slime(at: Vector2) -> CharacterBody2D:
	var slime := SLIME.instantiate() as CharacterBody2D
	slime.position = at
	_world.add_child(slime)
	slime.set_physics_process(false)
	return slime


func _health(actor: Node) -> Health:
	return actor.get_node("Health") as Health


func _ticks(count: int) -> void:
	for index in range(count):
		await physics_frame


func _rank(id: StringName) -> int:
	return int(_abilities.call("rank_of", id))


func _upgrade(id: StringName) -> bool:
	return bool(_abilities.call("apply_upgrade", id))


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
	return condition
