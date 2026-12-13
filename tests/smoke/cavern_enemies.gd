extends SceneTree

const Actor = preload("res://features/enemies/enemy_actor.gd")
const Player = preload("res://features/player/player.gd")
const Projectile = preload("res://features/combat/projectile.gd")
const WeaponDefinition = preload("res://data/definitions/weapon_definition.gd")
const PLAYER = preload("res://features/player/player.tscn")
const MITE := "res://features/enemies/crystal_mite.tscn"
const BAT := "res://features/enemies/glimmer_bat.tscn"
const SENTINEL := "res://features/enemies/geode_sentinel.tscn"
const SHARD := "res://features/combat/crystal_shard.tscn"
const CAVERN := "res://features/levels/crystal_caverns/cavern_environment.tscn"
const ELITE_MITE := "res://data/elites/prismatic_mite.tres"
const ELITE_SENTINEL := "res://data/elites/prismatic_sentinel.tres"

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for resource in [MITE, BAT, SENTINEL, SHARD, CAVERN, ELITE_MITE, ELITE_SENTINEL]:
		_check(ResourceLoader.exists(resource), "Authored Caverns resource exists: %s" % resource)
	if _failures == 0:
		await _check_mite()
		await _check_bat()
		await _check_sentinel()
		await _check_terrain()
	print("Cavern enemies smoke: %s checks, %s failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _check_mite() -> void:
	var hero := _hero(Vector2(130, 0))
	var mite := _enemy(MITE, hero)
	_check(mite.health.maximum == 28 and mite.xp_reward() == 5 and mite.contact_damage() == 6,
		"Mite uses authored health, XP and contact stats")
	await _frames(20)
	_check(mite.position.x > 25.0 and hero.health.current == 100, "Mite chases without remote contact damage")
	await _frames(65)
	_check(hero.health.current == 94, "Mite contact lands once until its cadence elapses")
	var previous := hero.health.current
	paused = true
	await _frames(90)
	_check(hero.health.current == previous, "Mite contact cadence pauses")
	paused = false
	mite.free()
	var elite := _enemy(MITE, hero, load(ELITE_MITE))
	_check(elite.health.maximum == 105 and elite.xp_reward() == 15 and elite.contact_damage() == 9,
		"Prismatic Mite combines Hard and elite scaling once")
	elite.free()
	hero.free()


func _check_bat() -> void:
	var hero := _hero(Vector2(108, 0))
	var bat := _enemy(BAT, hero)
	bat.set("_lunge_cooldown", 0.0)
	await _frames(10)
	_check(bat.get("_stage") == 1 and bat.position.is_equal_approx(Vector2.ZERO) and hero.health.current == 100,
		"Bat has a stationary warning before its swoop")
	hero.position = Vector2(105, 170)
	await _frames(49)
	_check(hero.health.current == 100 and absf(bat.position.y) < 12.0,
		"Stepping off the original warning avoids the committed swoop")
	bat.free()
	hero.free()


func _check_sentinel() -> void:
	var hero := _hero(Vector2(175, 0))
	var sentinel := _enemy(SENTINEL, hero)
	_check(sentinel.health.maximum == 85 and sentinel.xp_reward() == 12, "Sentinel uses authored health and XP")
	await _frames(31)
	_check(hero.health.current == 100 and get_nodes_in_group(&"enemy_projectiles").is_empty(),
		"Sentinel does not deal damage or create a projectile during early windup")
	paused = true
	await _frames(75)
	_check(get_nodes_in_group(&"enemy_projectiles").is_empty(), "Sentinel windup pauses")
	paused = false
	await _frames(22)
	_check(get_nodes_in_group(&"enemy_projectiles").size() == 1, "Sentinel launches only one hostile shard")
	await _frames(52)
	_check(hero.health.current == 90, "Shard follows real player hit rules and damages once")
	await _frames(22)
	_check(get_nodes_in_group(&"enemy_projectiles").is_empty(), "Impacted shards expire")
	sentinel.free()
	var elite := _enemy(SENTINEL, hero, load(ELITE_SENTINEL))
	_check(elite.health.maximum == 266 and elite.xp_reward() == 36 and elite.contact_damage() == 14,
		"Prismatic Sentinel scales original values once")
	var sprite := elite.get_node("Visual/Body") as Sprite2D
	var sprite_top := elite.to_local(sprite.to_global(sprite.get_rect().position)).y
	var caption: Variant = elite.get("_elite_caption_y")
	_check(caption is float and float(caption) < sprite_top - 10.0,
		"The elite title clears the scaled crystal silhouette and its windup motion")
	var title := elite.get_node_or_null("EliteTitle") as Label
	_check(title != null and title.z_index > 0 and title.text == "Prismatic Sentinel",
		"The caption renders above world scenery and retains the authored name")
	elite.free()
	hero.free()


func _check_terrain() -> void:
	var cave := (load(CAVERN) as PackedScene).instantiate()
	root.add_child(cave)
	cave.cover_view(Rect2(-300.0, -650.0, 600.0, 1300.0))
	_check(cave.get_node("PaintedCavern").scale.x > 1.0, "Cavern art covers taller playfields")
	var hero := _hero(Vector2(-55.0, -110.0))
	var sentinel := _enemy(SENTINEL, hero)
	var launch_origin := Vector2(-224.0, -110.0)
	sentinel.position = launch_origin
	await _frames(10)
	_check(sentinel.get("_phase") == 0 and sentinel.get("_obstructed"),
		"A solid crystal formation blocks Sentinel windup until the line is clear")
	sentinel.free()
	var shard := (load(SHARD) as PackedScene).instantiate() as Projectile
	var weapon := WeaponDefinition.new()
	weapon.damage = 10
	weapon.projectile_speed = 240.0
	weapon.projectile_lifetime = 1.3
	root.add_child(shard)
	shard.launch(launch_origin, Vector2.RIGHT, weapon)
	await _frames(19)
	_check(is_instance_valid(shard) and shard.velocity.is_zero_approx()
		and shard.position.x < -145.0 and hero.health.current == 100,
		"A launched shard impacts solid crystal before reaching the hero")
	await _frames(60)
	_check(hero.health.current == 100 and get_nodes_in_group(&"enemy_projectiles").is_empty(),
		"Wall impacts remove hostile shards without damaging the hero")
	hero.free()
	cave.free()


func _hero(at: Vector2) -> Player:
	var hero := PLAYER.instantiate() as Player
	hero.position = at
	root.add_child(hero)
	return hero


func _enemy(path: String, hero: Player, variant: Resource = null) -> Actor:
	var actor := (load(path) as PackedScene).instantiate() as Actor
	actor.target = hero
	if variant != null:
		actor.configure_elite(variant)
		actor.configure_spawn(1.25, 1.05, 1.15)
	root.add_child(actor)
	return actor


func _frames(amount: int) -> void:
	for frame in amount:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr(label)
