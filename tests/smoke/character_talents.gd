extends SceneTree

const Roster = preload("res://data/character_roster.gd")
const Player = preload("res://features/player/player.gd")
const PLAYER := preload("res://features/player/player.tscn")
const SLIME := preload("res://features/enemies/forest_slime.tscn")

var _world: Node2D
var _effects: Node2D
var _hero: Player
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _starlit_echo()
	await _rooted_courage()
	await _companion_bond()
	print("Character talents smoke: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _starlit_echo() -> void:
	if not _build_hero(&"aster", 1.2):
		return
	_check(_hero.get_node_or_null("CharacterTalent") != null, "Aster starts with Starlit Echo")
	_hero.abilities.apply_upgrade(&"arcane_bolt")
	var primary := _target_at(Vector2(112, 0))
	var alternate := _target_at(Vector2(100, 90))
	await _ticks(167)
	_check(primary.current == 936 and alternate.current == 1000,
		"The first four effective bolts leave the alternate target unharmed")
	paused = true
	await _ticks(60)
	_check(primary.current == 936 and alternate.current == 1000, "Pausing stops casting and bonus counts")
	paused = false
	await _ticks(37)
	_check(primary.current == 920 and alternate.current == 993,
		"The fifth cast also hits a different target for 45 percent of the effective bolt damage")
	await _ticks(215)
	_check(primary.current == 840 and alternate.current == 986,
		"The tenth ordinary cast creates exactly the second bonus bolt")
	if not _build_hero(&"aster"):
		return
	primary = _target_at(Vector2(112, 0))
	await _ticks(168)
	_check(primary.current == 960, "A fresh run resets the Echo counter")
	await _ticks(36)
	_check(primary.current == 945, "The fifth cast can fall back to its original target")
	_hero.stop_run()
	await _ticks(235)
	_check(primary.current == 945 and _hero.get_node_or_null("CharacterTalent") == null,
		"A finished run removes the talent and stops further casts")


func _rooted_courage() -> void:
	if not _build_hero(&"bram"):
		return
	var nearby := _target_at(Vector2(70, 0))
	await _ticks(14)
	_check(_hero.health.maximum == 120 and is_equal_approx(_hero.effective_move_speed(), 174.8),
		"Bram starts with the authored maximum HP and movement speed")
	_check(_hero.abilities.rank_of(&"spirit_blades") == 1 and _hero.abilities.bolt == null
		and _effects.get_child_count() == 0 and nearby.current == 992,
		"Spirit Blades is a real starting attack without Arcane Bolt")
	for rank in 3:
		_hero.abilities.apply_upgrade(&"iron_guard")
	_check(not _hero.receive_damage(0) and _hero.abilities.damage_after_guard(100) == 76,
		"Zero incoming damage does not activate Rooted Courage")
	_check(_hero.receive_damage(20) and _hero.health.current == 105
		and _hero.abilities.damage_after_guard(100) == 61,
		"Bram's trigger hit uses existing guard, then Rooted Courage adds 15 points")
	_check(not _hero.receive_damage(20) and _hero.health.current == 105,
		"Rooted Courage does not bypass damage invulnerability")
	paused = true
	await _ticks(140)
	_check(_hero.abilities.damage_after_guard(100) == 61, "Pause freezes the talent's duration")
	paused = false
	await _ticks(30)
	_check(_hero.receive_damage(20) and _hero.health.current == 93,
		"A surviving hit during Rooted Courage uses the temporary damage reduction")
	_hero.abilities.apply_upgrade(&"iron_guard")
	_check(_hero.abilities.damage_after_guard(100) == 60 and _hero.abilities.damage_after_guard(1) == 1,
		"Rooted Courage obeys the existing reduction cap and minimum damage")
	await _ticks(95)
	_check(_hero.abilities.damage_after_guard(100) == 68, "Protection expires without refreshing on later hits")
	_check(_hero.receive_damage(20) and _hero.abilities.damage_after_guard(100) == 68,
		"A surviving hit during cooldown does not renew the protection")
	await _ticks(365)
	_check(_hero.receive_damage(20) and _hero.abilities.damage_after_guard(100) == 60,
		"The talent may activate again after eight seconds of active play")
	_hero.health.damage(1000)
	await _ticks(2)
	_check(_hero.get_node_or_null("CharacterTalent") == null and _hero.abilities.damage_after_guard(100) == 68,
		"Death removes the talent and clears its temporary bonus")


func _companion_bond() -> void:
	if not _build_hero(&"lumi", 1.2):
		return
	# At this distance only the central visible thorn intersects; the companion's nearest target stays separate.
	var primary := _target_at(Vector2(204, 0))
	var near_companion := _target_at(Vector2(164, -151))
	var away := _target_at(Vector2(-230, -39))
	var companion := _hero.abilities.get_node_or_null("HealingSprite")
	_check(_hero.health.maximum == 90 and is_equal_approx(_hero.effective_move_speed(), 199.5),
		"Lumi starts with the authored maximum HP and movement speed")
	_check(_hero.abilities.rank_of(&"thorn_volley") == 1 and _hero.abilities.rank_of(&"healing_sprite") == 1
		and _hero.abilities.bolt == null and companion != null,
		"Lumi has exactly the authored thorn and companion starters")
	_hero.health.damage(8)
	await _ticks(3)
	_check(_effects.get_child_count() == 3, "Lumi fires Thorn Volley at the start of combat")
	_hero.abilities.get_node("ThornVolley").set_physics_process(false)
	await _ticks(42)
	_check(primary.current == 990 and near_companion.current == 1000 and _hero.health.current == 82,
		"Thorn Volley deals real damage before the first companion pulse")
	paused = true
	await _ticks(300)
	_check(near_companion.current == 1000 and _hero.health.current == 82,
		"Pause freezes both pulses and healing")
	paused = false
	await _ticks(197)
	_check(near_companion.current == 993 and primary.current == 990,
		"The first pulse uses effective magic damage and targets the foe closest to the companion")
	_check(_hero.abilities.apply_upgrade(&"healing_sprite") and _hero.abilities.get_node("HealingSprite") == companion,
		"A Healing Sprite upgrade reuses Lumi's companion")
	_hero.abilities.set_run_magic_bonus(&"arcane_surge", 0.12)
	near_companion.damage(1000)
	await _ticks(244)
	_check(primary.current == 982 and not is_instance_valid(near_companion) and away.current == 1000,
		"The next pulse ignores dead and distant foes and applies the run damage bonus")
	await _ticks(240)
	_check(primary.current == 974 and _hero.health.current == 87,
		"Repeat offensive pulses preserve Healing Sprite's original healing cadence")
	_hero.stop_run()
	await _ticks(244)
	_check(not is_instance_valid(companion) and primary.current == 974,
		"Ending the run removes the only companion and stops its attacks")
	if not _build_hero(&"aster"):
		return
	_hero.basic_attack.set_physics_process(false)
	_hero.abilities.apply_upgrade(&"healing_sprite")
	primary = _target_at(Vector2(100, 0))
	await _ticks(245)
	_check(primary.current == 1000, "Aster's Healing Sprite keeps its ordinary support behavior")


func _build_hero(id: StringName, magic := 1.0) -> bool:
	if is_instance_valid(_world):
		_world.free()
	_world = Node2D.new()
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	root.add_child(_world)
	_effects = Node2D.new()
	_world.add_child(_effects)
	_hero = PLAYER.instantiate() as Player
	if not _check(_hero.configure_run(Roster.new().find(id), 0, magic), "The roster configures %s" % id):
		_hero.free()
		return false
	_world.add_child(_hero)
	_hero.basic_attack.set("projectile_parent", _effects)
	_hero.abilities.projectile_parent = _effects
	return true


func _target_at(at: Vector2) -> Node:
	var actor := SLIME.instantiate() as CharacterBody2D
	actor.position = at
	_world.add_child(actor)
	actor.set_physics_process(false)
	var health := actor.get_node("Health")
	health.configure(1000)
	return health


func _ticks(count: int) -> void:
	for step in count:
		await physics_frame


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
	return condition
